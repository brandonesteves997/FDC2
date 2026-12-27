// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// FDC2 Studio document and files (S1: canvas, screens and files; S2: layout and items). Exposed to QML as "Studio".
//
// - The open theme is a ThemeDoc (theme package v2). Every change goes through here, so undo / redo
//   (50 steps) and autosave cover everything; later phases add their edits the same way.
// - The canvas shows the real head-unit screen: the open theme is unpacked into the Studio's own data
//   folder as the layout "studio_canvas" and shown by the shared library.
// - Library: <studio data>/library/*.fdc2theme. Old step 18/19 themes come from the Head Unit's data
//   folder (<hu data>/layouts) and are converted to v2.
// - Export to USB writes <stick>/FDC2/themes/<name>.fdc2theme.
// - S2: the canvas is edited with the shared library's own editor (LayoutManager / ThemeManager, the same code
//   the in-car editor used). Every change it makes is read back here (LayoutManager::liveJson), merged into the
//   package (ThemePackage::mergeLegacy) and recorded as one undo step, so undo / redo / autosave / Save cover it.
//   Night view shows and edits the night palette on the same canvas.

#include <QFileInfo>
#include <QQuickItem>
#include <QJsonObject>
#include <QList>
#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QImage>
#include <QVariantList>
#include <QVariantMap>

#include "themepackage.h"

class FDC2Core;
class StudioChecks;

class StudioBackend : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool hasDoc READ hasDoc NOTIFY docChanged)
    // true while an item is being dragged, resized or turned on the canvas: moving widgets (the 3D Model) pause, so
    // the drag stays smooth
    Q_PROPERTY(bool interacting MEMBER m_interacting NOTIFY interactingChanged)
    // the item being moved or resized and where it is right now (x, y, w, h: fractions of the screen area). The canvas
    // draws that one item there straight away; the layout itself changes once, when the mouse is let go.
    Q_PROPERTY(QString liveId MEMBER m_liveId NOTIFY liveChanged)
    Q_PROPERTY(QVariantMap liveRect MEMBER m_liveRect NOTIFY liveChanged)
    Q_PROPERTY(QString docName READ docName NOTIFY docChanged)
    Q_PROPERTY(QString docAuthor READ docAuthor NOTIFY docChanged)
    Q_PROPERTY(QString docPath READ docPath NOTIFY docChanged)
    Q_PROPERTY(QString profileId READ profileId NOTIFY docChanged)
    Q_PROPERTY(QVariantMap profile READ profile NOTIFY docChanged)
    // S3: clicking a Library theme shows it on the canvas before it is opened (Open then opens it)
    Q_PROPERTY(QString previewPath READ previewPath NOTIFY previewChanged)
    Q_PROPERTY(QVariantMap shownProfile READ shownProfile NOTIFY previewChanged)   // the screen the canvas shows now
    Q_PROPERTY(QVariantMap madeFor READ madeFor NOTIFY docChanged)
    Q_PROPERTY(QString vehicleId READ vehicleId NOTIFY docChanged)
    Q_PROPERTY(QString vehicleName READ vehicleName NOTIFY docChanged)
    Q_PROPERTY(bool dirty READ dirty NOTIFY docChanged)
    Q_PROPERTY(bool canUndo READ canUndo NOTIFY docChanged)
    Q_PROPERTY(bool canRedo READ canRedo NOTIFY docChanged)
    Q_PROPERTY(QVariantList library READ library NOTIFY filesChanged)
    Q_PROPERTY(QVariantList legacyThemes READ legacyThemes NOTIFY filesChanged)
    Q_PROPERTY(QVariantList savedWidgets READ savedWidgets NOTIFY filesChanged)      // { name, file, url (picture), aspect, count }
    Q_PROPERTY(QVariantList usbTargets READ usbTargets NOTIFY filesChanged)
    Q_PROPERTY(QString autosaveTime READ autosaveTime NOTIFY filesChanged)
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)
    Q_PROPERTY(QString canvasKey READ canvasKey CONSTANT)
    Q_PROPERTY(bool nightView READ nightView NOTIFY docChanged)                 // S2: the canvas shows the night palette
    Q_PROPERTY(QString themeMode READ themeMode NOTIFY docChanged)              // S2: head_unit | cluster
    Q_PROPERTY(QStringList clusterMissing READ clusterMissing NOTIFY docChanged) // S2: what Cluster mode still needs
    // S3e: card outlines saved from the shape points editor ("Custom shape 1", "2" ...), shared by every theme
    Q_PROPERTY(QVariantList customShapes READ customShapes NOTIFY customShapesChanged)
    // S3g: the themes and parts folder (themes/, faces/, needles/, rings/, patterns/, pictures/, shapes/); nothing is built in
    Q_PROPERTY(QString libraryRoot READ libraryRoot NOTIFY filesChanged)
    // S3v: the pipette: a colour picker's pipette button freezes a picture of the Studio window; the next click
    // anywhere on it takes the colour under the pointer
    Q_PROPERTY(bool pipetteOn READ pipetteOn NOTIFY pipetteChanged)
    // S3v: the Buttons item whose sub menu the canvas shows open (its sub menu settings are being changed; "" = none)
    Q_PROPERTY(QString showMenuFor MEMBER m_showMenuFor NOTIFY showMenuChanged)
    Q_PROPERTY(QVariantMap assets READ assets NOTIFY filesChanged)

public:
    StudioBackend(FDC2Core &core, const QString &studioDataDir, const QString &headUnitDataDir, QObject *parent = nullptr);

    bool hasDoc() const { return !m_doc.isEmpty(); }
    QString docName() const { return m_doc.name(); }
    QString docAuthor() const { return m_doc.manifest.value("author").toString(); }
    QString docPath() const { return m_path; }
    QString profileId() const;
    QVariantMap profile() const;
    QString vehicleId() const;
    QVariantMap madeFor() const;                                // what the theme is made for: { src: all | obd | can, year, speed }
    QString vehicleName() const;
    bool dirty() const { return hasDoc() && m_doc != m_saved; }
    bool canUndo() const { return !m_undo.isEmpty(); }
    bool canRedo() const { return !m_redo.isEmpty(); }
    QVariantList library() const { return m_library; }
    QVariantList legacyThemes() const { return m_legacy; }
    QVariantList savedWidgets() const { return m_savedWidgets; }
    QVariantList usbTargets() const { return m_usb; }
    QString autosaveTime() const { return m_autosaveTime; }
    QString status() const { return m_status; }
    QString canvasKey() const { return QStringLiteral("studio_canvas"); }
    bool nightView() const { return m_nightView; }
    QString themeMode() const { return ThemePackage::themeMode(m_doc); }
    QStringList clusterMissing() const { return ThemePackage::clusterMissing(m_doc); }
    const ThemeDoc &doc() const { return m_doc; }
    void setChecks(StudioChecks *checks) { m_checks = checks; }  // S3: Export asks it whether the last check run passed
    // S3: the first standards check that blocks Save ("" = none): Cluster mode's required items, covered lamps or speed
    QString saveBlocker() const;

    // files
    Q_INVOKABLE void refresh();                                 // re-read library, old themes and USB sticks
    Q_INVOKABLE bool openFile(const QString &path);
    Q_INVOKABLE bool openLegacy(const QString &key);            // convert one old theme and open it (unsaved)
    Q_INVOKABLE QString convertAll();                           // convert every old theme into the Library
    Q_INVOKABLE bool save(const QString &previewFile);          // previewFile: PNG grabbed from the canvas ("" = keep)
    Q_INVOKABLE bool saveAs(const QString &name, const QString &previewFile);
    Q_INVOKABLE void attachPreview(const QString &previewFile);  // canvas picture, stored after the save
    Q_INVOKABLE QString exportTo(const QString &folder, bool intoFolder = false);      // writes <stickRoot>/FDC2/themes/<name>.fdc2theme
    Q_INVOKABLE QString previewTempFile() const { return m_studioDir + QStringLiteral("/autosave/preview.png"); }
    Q_INVOKABLE void restoreAutosave();
    Q_INVOKABLE void discardAutosave();
    // S2 library
    // empty theme (unsaved, named when it is first saved) for a screen of this size and resolution, starting
    // from a colour set; a matching screen profile is used, or one is added
    Q_INVOKABLE void newTheme(double diagonalIn, int widthPx, int heightPx, const QString &colourSet, const QString &vehicleId = QString(), const QString &src = QString(), int year = 0, const QString &speed = QString());   // S3e: the car chosen before starting
    Q_INVOKABLE void setMadeFor(const QString &src, int year, const QString &speed = QString());   // all | obd | can; the car's year (0 = the car's own)
    Q_INVOKABLE bool duplicateFile(const QString &path);
    Q_INVOKABLE bool renameFile(const QString &path, const QString &name);
    Q_INVOKABLE bool deleteFile(const QString &path);

    // edits (each one is an undo step)
    Q_INVOKABLE void setProfile(const QString &id);
    Q_INVOKABLE void setVehicle(const QString &id);
    Q_INVOKABLE void setName(const QString &name);
    Q_INVOKABLE void setAuthor(const QString &author);
    Q_INVOKABLE void setThemeMode(const QString &mode);          // S2: head_unit | cluster
    Q_INVOKABLE void setNightView(bool on);                       // S2: not an edit (no undo step)
    Q_INVOKABLE bool mouseIn(QQuickItem *item) const;            // the mouse really is over it now
    Q_INVOKABLE double lastPress() const { return m_lastPress; }  // when a mouse button last went down: hover tips give way to a click
    Q_INVOKABLE void hold(bool on) { m_held = on; }  // one undo step until it is let go
    Q_INVOKABLE QString browseFolder(const QString &title, const QString &from = QString()) const;   // "" = nothing chosen
    Q_INVOKABLE void openFolder(const QString &name) const;       // a folder of the themes and parts folder, in the PC's own files
    Q_INVOKABLE bool saveCopyTo();
    Q_INVOKABLE QString browseTheme();
    // several edits as one Undo step: take the mark before the first, join after the last
    Q_INVOKABLE int undoMark();
    Q_INVOKABLE void undoJoin(int mark);
    Q_INVOKABLE void undo();
    Q_INVOKABLE void redo();

    // shared by the window and the command-line tools
    static ThemeDoc convertLegacy(FDC2Core &core, const QJsonObject &layoutFile, const QString &key,
                                  const QString &profileId, const QString &author);
    static QString convertFolder(FDC2Core &core, const QString &headUnitDataDir, const QString &outDir,
                                 bool overwrite, int *converted = nullptr);
    static ThemePackage::LegacySources sources(FDC2Core &core);
    // S2 test (command line): open FILE on the canvas, read it back twice and check nothing drifts
    static int canvasRoundTrip(FDC2Core &core, const QString &file);

    QString previewPath() const { return m_previewPath; }
    QVariantMap shownProfile() const;
    Q_INVOKABLE bool previewFile(const QString &path);
    // S3: where a picture really has something drawn: [x0, y0, x1, y1] as fractions (the selection box hugs it)
    Q_INVOKABLE QVariantList inkBounds(const QVariant &image) const;
    Q_INVOKABLE void endFilePreview();
    // S3e: custom card shapes: [{ name, pts: [x0, y0, x1, y1 ...] (fractions), smooth }], kept in the Studio's data folder
    QVariantList customShapes() const { return m_customShapes; }
    Q_INVOKABLE QString saveCustomShape(const QVariantList &pts, bool smooth);   // returns the new name
    Q_INVOKABLE void deleteCustomShape(int index);

    QString libraryRoot() const { return m_libRoot; }
    static QString libraryRootFor(const QString &studioDir);   // S3g: the chosen folder, or the default one
    QVariantMap assets() const { return m_assets; }   // folder name -> [{ name, file, url }]
    Q_INVOKABLE bool setLibraryRoot(const QString &path);
    Q_INVOKABLE void rescanAssets();
    // ---- widgets people make (library: widgets/my widgets/): a saved one is <name>.fdc2widget, a zip like a theme with only
    // its items in it (places as shares of their own box) and what they use; a code one is a folder (fdc2ui/codewidget.h)
    Q_INVOKABLE bool saveWidget(const QString &name, const QStringList &ids, const QString &canvasPng, const QVariantList &stage);   // stage: x, y, w, h of the item area in the picture (shares)
    Q_INVOKABLE QStringList insertWidget(const QString &file, double cx, double cy);   // the new items' ids
    Q_INVOKABLE bool deleteWidget(const QString &file);
    Q_INVOKABLE QString addWidgetFile();                                               // from this PC
    // S3g: put a picture from a parts folder (or anywhere) into the open theme. kind: "face" / "needle" (one gauge,
    // itemId) or "picture" (a Picture item). Returns the name the theme knows it by, or "" (status says why).
    Q_INVOKABLE QVariantMap useMade(const QString &kind, const QString &file);   // materials, scenes, cogs, lettering, icons: into the theme
    Q_INVOKABLE QString slugOf(const QString &s) const;
    static QString python();                                     // the Python the converters run on
    static QString textureName(const QFileInfo &fi);             // a texture zip's name without its _1k, .blend ...
    static QString textureSlug(const QFileInfo &fi);
    static bool packTexture(const QString &from, const QString &to, const QString &slug, const QJsonObject &maps, QString *why);
    Q_INVOKABLE bool saveMaterial(const QString &name, const QVariantMap &data);
    Q_INVOKABLE QString useAsset(const QString &kind, const QString &file, const QString &itemId);
    // S3g: pick a picture on the computer and copy it into one of the parts folders (faces, needles, rings,
    // patterns, pictures). Returns the copy's path, or "" (cancelled, or no file picker: the status says what to do).
    Q_INVOKABLE QString addFromComputer(const QString &folder);
    Q_INVOKABLE QString addCarModel();          // converts a .glb into models/<name>; returns its id
    Q_INVOKABLE QString addSceneModel(const QString &kind);   // model | ground | edging | prop | fx: the same, into its own folder
    Q_PROPERTY(bool canBrowse READ canBrowse CONSTANT)
    bool canBrowse() const;
    Q_INVOKABLE void clearAsset(const QString &kind, const QString &itemId);

    // S3v: the pipette (see pipetteOn): start from any item of the window, read a colour at a window point
    // ("#RRGGBB"), and end it with the chosen colour ("" = cancelled), which every waiting picker hears
    Q_INVOKABLE void startPipette(QObject *anyItem);
    Q_INVOKABLE QString colourAt(double x, double y) const;
    Q_INVOKABLE void endPipette(const QString &colour);
    bool pipetteOn() const { return m_pipetteOn; }

signals:
    void pointerDown();
    void pipetteChanged();
    void showMenuChanged();
    void pipetted(const QString &colour);
    void customShapesChanged();
    void previewChanged();
    void docChanged();
    void interactingChanged();
    void liveChanged();
    void filesChanged();
    void modelsChanged();
    void statusChanged();
    void canvasReloaded(bool opened);               // S2: another theme opened (true) or undo / redo (false): the Edit panel resets

private:
    QString textureDir(const QFileInfo &fi) const;
    void readTextures();                                       // texture zips made ready one by one in the background
    bool m_texBusy = false;
    bool m_pipetteOn = false;
    QString m_showMenuFor;
    QImage m_pipetteImg;
    double m_pipetteK = 1;
    ThemeDoc withCar(const ThemeDoc &d) const;          // S3e: the doc with its car written into the manifest
    QVariantList m_customShapes;
    QString m_libRoot;
    QVariantList scanMade(const QString &kind) const;
    QVariantMap m_assets;
    void ensureLibraryFolders();
    static QString defaultLibraryRoot();
    void loadCustomShapes();
    void writeCustomShapes();
    void setStatus(const QString &s);
    int importOldThemes();                          // S2: old themes go straight into the Library (once each)
    void edit(const ThemeDoc &next);                // records an undo step, then shows the change
    void showOnCanvas();
    void record(const ThemeDoc &next);              // S2: an edit already on the canvas (undo step, no re-install)
    bool eventFilter(QObject *o, QEvent *e) override;
    void adoptScreen(const ThemeDoc &d);
    void fitTo(ThemeDoc *doc, const QVariantMap &from, const QVariantMap &to) const;
    void syncFromCanvas();                          // S2: read the editor's changes back into the package
    void autosave();
    void clearAutosave();
    QString libraryDir() const;
    QString autosaveFile() const;
    QString uniquePath(const QString &name, const QString &keepPath) const;
    void openDoc(const ThemeDoc &doc, const QString &path, const ThemeDoc &saved, const QString &msg);

    FDC2Core &m_core;
    QString m_studioDir, m_huDir;
    ThemeDoc m_doc, m_saved, m_autosaved;
    QString m_path;
    QList<ThemeDoc> m_undo, m_redo;
    QVariantList m_library, m_legacy, m_usb, m_savedWidgets;
    void scanWidgets();
    bool m_allowExample = false;
    QString m_autosaveTime;
    bool m_autosavedHere = false;                   // the autosave file is this session's own
    QString m_status;
    QTimer m_autosaveTimer;
    double m_lastPress = 0;
    bool m_held = false;                            // a slider is being held (see hold())
    QTimer m_syncTimer;                             // S2: a burst of editor changes becomes one undo step
    QJsonObject m_lastCanvas;                       // S2: the canvas theme as last installed or read back
    bool m_applying = false;                        // S2: true while the Studio itself writes the canvas
    bool m_nightView = false;
    StudioChecks *m_checks = nullptr;
    QString m_previewPath;
    QString m_shownId;
    ThemeDoc m_previewDoc;
    bool m_interacting = false;
    QString m_liveId;
    QVariantMap m_liveRect;
};
