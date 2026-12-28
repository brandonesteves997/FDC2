// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
#include <QElapsedTimer>
#include <QByteArray>
#include <QHash>
#include <QJsonObject>
#include <QObject>
#include <QRectF>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <functional>
#include <QVariantList>

class VehicleState;
class Config;
class ThemeManager;

// Widget engine data source (exposed to QML as "Layouts").
//
// Layout files live in <dataDir>/layouts/<key>.json:
//   { "name": "Daily Cruise", "wing_fraction": 0.27,
//     "widgets": [ { "id": "speed", "type": "speed", "style": "digital",
//                    "region": "left", "weight": 3 }, ... ] }
//   region : top | left | right | bottom   (centre is the CarPlay/camera viewport)
//   type   : rpm speed coolant oil fuel volt throttle clock obc lamps roof
//   style  : dial | bar | digital | text   (gauge types only)
//   weight : relative size inside its region
// Missing/empty built-in presets are (re)written from built-in copies.
//
// STEP 18: a layout file is now a THEME. Besides the widgets it holds a "theme" block with the
// complete colour set (every colour role) and the look settings (radius, outlines, shift light,
// clock / trip-computer style, night twin), plus the key of the themes\\ folder that supplies the
// dial / needle / info graphics. Choosing a layout therefore switches layout AND colours together.
// Files without a "theme" block are migrated once at start-up (see migrateFiles).
//
// Preset logic: the user's choice is saved in config.json. While the Sport flag
// (PT-CAN 0x545, read-only) is active the config "sport_layout_preset" is shown;
// when Sport ends the user's own choice returns.
class LayoutManager : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString activeKey READ activeKey NOTIFY changed)
    Q_PROPERTY(QString activeName READ activeName NOTIFY changed)
    Q_PROPERTY(bool sportAuto READ sportAuto NOTIFY changed)
    Q_PROPERTY(double wingFraction READ wingFraction NOTIFY changed)
    Q_PROPERTY(QVariantList presets READ presets NOTIFY presetsChanged)
    Q_PROPERTY(QVariantList topWidgets READ topWidgets NOTIFY changed)
    Q_PROPERTY(QVariantList leftWidgets READ leftWidgets NOTIFY changed)
    Q_PROPERTY(QVariantList rightWidgets READ rightWidgets NOTIFY changed)
    Q_PROPERTY(QVariantList bottomWidgets READ bottomWidgets NOTIFY changed)
    Q_PROPERTY(QVariantList freeWidgets READ freeWidgets NOTIFY changed)   // free-placed widgets (x,y,w,h = fractions of the stage)
    Q_PROPERTY(QString stage READ stage NOTIFY changed)                    // "grid" (4 regions + viewport) or "free" (whole screen is free)
    // --- Edit Layout mode ---
    Q_PROPERTY(double designAspect READ designAspect NOTIFY changed)       // shape (width / height) of the screen the theme was made for; 0 = unknown
    Q_PROPERTY(bool editing READ editing NOTIFY editingChanged)
    Q_PROPERTY(bool dirty READ dirty NOTIFY changed)          // unsaved changes
    Q_PROPERTY(bool isBuiltin READ isBuiltin NOTIFY changed)  // active preset is one of the 3 built-ins
    Q_PROPERTY(bool canUndo READ canUndo NOTIFY changed)
    Q_PROPERTY(bool canRedo READ canRedo NOTIFY changed)
    Q_PROPERTY(int histVer READ histVer NOTIFY changed)         // goes up with every recorded change: lets a toast know its UNDO is still the latest step
    Q_PROPERTY(bool styling READ styling NOTIFY stylingChanged)  // the side-menu style editor is open

public:
    LayoutManager(VehicleState *vehicle, Config *config, ThemeManager *theme, QObject *parent = nullptr);

    // step 18: the active Theme's colour block (ThemeManager reads it)
    QJsonObject themeObject() const { return m_themeObj; }
    void onPresetPicked(const QString &key);                           // copy a colour preset into the active theme
    void onColourEdited(const QJsonObject &block, const QString &presetKey);

    QString activeKey() const { return m_activeKey; }
    QString activeName() const { return m_activeName; }
    bool sportAuto() const { return m_sport; }
    double wingFraction() const { return m_wing; }
    QVariantMap activeCar() const { return m_car.toVariantMap(); }      // S3e: the car the theme on screen was made for
    QVariantList presets() const { return m_presets; }
    QVariantList topWidgets() const { return m_regions.value("top"); }
    QVariantList leftWidgets() const { return m_regions.value("left"); }
    QVariantList rightWidgets() const { return m_regions.value("right"); }
    QVariantList bottomWidgets() const { return m_regions.value("bottom"); }
    QVariantList freeWidgets() const { return m_regions.value("free"); }
    double designAspect() const { return m_designAspect; }
    // where every free item goes on a screen of this shape (screenfit.h): [{ x, y, w, h }] in the order of freeWidgets
    Q_INVOKABLE QVariantList fitted(double screenAspect, bool backgroundPicture) const;
    // the frame the background picture is cropped to, in fractions of the screen
    Q_INVOKABLE QRectF fitFrame(double screenAspect) const;
    QString stage() const { return m_stage; }

    bool editing() const { return m_editing; }
    bool dirty() const { return m_dirty; }
    bool styling() const { return m_styling; }
    bool canUndo() const { return !m_undo.isEmpty(); }
    bool canRedo() const { return !m_redo.isEmpty(); }
    int histVer() const { return m_histVer; }
    bool isBuiltin() const;

    Q_INVOKABLE void select(const QString &key);     // user picked a preset
    Q_INVOKABLE void rescan();                        // S1: theme files were added or replaced on disk
    void reloadAndSelect(const QString &key);         // S1: re-read the list, then show this theme (re-reads its file)
    QString layoutsDir() const { return m_dir; }
    // S2: the active theme as it is in memory now (the Studio reads edits back from it). A colour set being
    // previewed is not part of the theme, so the real colours are reported while a preview shows.
    QJsonObject liveJson() const
    {
        QJsonObject o = toJson();
        if (!m_previewBackup.isEmpty())
            o.insert(QStringLiteral("theme"), m_previewBackup);
        return o;
    }
    static QVariantList shapesFromJson(const QJsonObject &layoutFile);   // item rectangles of a layout file
    static QJsonObject builtinLayout(const QString &key);                // built-in copy ("" when not built in)
    static QStringList builtinKeys();

    // Edit Layout mode (all changes are in memory until saved)
    Q_INVOKABLE void startEdit();
    Q_INVOKABLE void cancelEdit();                    // throw away unsaved changes
    Q_INVOKABLE void saveAndExit();                   // overwrite the active preset file
    Q_INVOKABLE void saveAsNew();                     // new preset "Custom N", becomes active
    Q_INVOKABLE void resetToDefault();                // built-in presets only
    Q_INVOKABLE void deletePreset();                  // custom presets only
    Q_INVOKABLE void cycleStyle(const QString &id);
    Q_INVOKABLE void resizeWidget(const QString &id, double delta);
    Q_INVOKABLE void removeWidget(const QString &id);
    Q_INVOKABLE void nudgeWidget(const QString &id, double dx, double dy);   // free widgets only
    Q_INVOKABLE void toggleBare(const QString &id);                          // free widgets only: card on/off
    // Tap-to-pick editing (no dragging): both return the id of the widget now in the slot.
    Q_INVOKABLE QString setWidgetType(const QString &id, const QString &type);   // change what a card shows
    Q_INVOKABLE QString addWidgetAt(const QString &type, const QString &region,
                                    const QString &afterId);                     // afterId "" = at the end
    Q_INVOKABLE void adjustWings(double delta);
    // Side menu: previews (rects are fractions of the stage) and placing widgets anywhere.
    Q_INVOKABLE void setSportPreview(bool on);                          // menu: show the Sport layout now
    Q_INVOKABLE void previewSportLayout(bool active, const QString &key); // menu: try a Sport layout ("" = keep mine)
    Q_INVOKABLE void createBlank();                       // new empty layout, becomes active
    Q_INVOKABLE void deleteLayout(const QString &key);    // custom ones are deleted, built-in ones hidden; the last one stays
    Q_INVOKABLE int hiddenCount() const;
    Q_INVOKABLE void renameLayout(const QString &key, const QString &name);   // your own themes only
    Q_INVOKABLE void restoreHidden();                     // bring back hidden built-in themes
    Q_INVOKABLE QVariantList currentShapes() const;
    Q_INVOKABLE QVariantList layoutShapes(const QString &key) const;
    Q_INVOKABLE QString placeWidget(const QString &type, double x, double y, double w, double h,
                                    const QString &shape, bool bare, const QString &style,
                                    bool clip, double fade);
    Q_INVOKABLE void moveLayer(const QString &id, int dir);                      // +1 = one layer towards the front, -1 = one layer back
    Q_INVOKABLE void updateWidget(const QString &id, const QVariantMap &props);   // style, shape, bare, clip, fade, x, y, w, h
    Q_INVOKABLE void removePlaced(const QString &id);
    Q_INVOKABLE void setSnap(bool on) { m_snap = on; }          // auto-align on/off for the next place/update
    // Style editor: stays open until finishStyle (name + save) or cancelStyle (discard)
    Q_INVOKABLE void beginStyle(bool blank);              // blank = new empty style, else edit the current one
    Q_INVOKABLE void finishStyle(const QString &name);
    Q_INVOKABLE void saveStyleAsNew(const QString &name);      // original style stays as it was
    Q_INVOKABLE void overwriteStyle(const QString &target);    // save over another custom style
    Q_INVOKABLE void previewPreset(const QString &key);        // show colours without saving
    Q_INVOKABLE void endPreview();                             // put the real colours back
    Q_INVOKABLE void cancelStyle();
    Q_INVOKABLE int histMark() const { return m_undo.size(); }   // remember where the history is ...
    Q_INVOKABLE void histTrim(int n);                          // ... and forget everything after it (a new item that was never confirmed)
    Q_INVOKABLE void beginBatch();                             // several updateWidget calls count as ONE undo step
    Q_INVOKABLE void endBatch();
    Q_INVOKABLE void undo();                                   // step back one change (up to 30)
    Q_INVOKABLE void redo();
    Q_INVOKABLE void revertToSaved();                          // back to how the theme was when the editor opened

signals:
    void themeDataChanged(const QJsonObject &block, const QString &name);
    void changed();
    void presetsChanged();
    void editingChanged();
    void stylingChanged();

private:
    QJsonObject withColoursOf(const QString &key, const QJsonObject &keep) const;
    void seedDefaults();
    void migrateFiles();                              // adds the \"theme\" block to older layout files
    QJsonObject migratedTheme(const QString &key);    // paired colour preset (built-ins) or the user's theme
    bool saveThemeBlock();                            // writes only the \"theme\" block of the active file
    void publishTheme();
    void refreshPresets();
    bool hasPreset(const QString &key) const;
    QString fallbackKey() const;
    bool apply(const QString &key);
    void parse(const QJsonObject &o);
    void poll();
    void touch();                                     // mark dirty + notify
    QString uniqueId(const QString &type);
    bool take(const QString &id, QString *region, int *index, QVariantMap *out);
    bool mutateWidget(const QString &id, const std::function<void(QVariantMap &)> &fn);
    QJsonObject toJson() const;
    bool saveFile(const QString &key);
    void convertToFree();
    bool persistActive();
    struct Snap { QHash<QString, QVariantList> regions; QString stage; double wing = 0.3; };
    Snap snap() const;
    void recordUndo(const Snap &before, const QString &coalesceId = QString());
    void restoreSnap(const Snap &s);
    void clearHistory() { m_undo.clear(); m_redo.clear(); m_undoId.clear(); }
    QList<Snap> m_undo, m_redo;
    QString m_undoId;
    QElapsedTimer m_undoClock;
    int m_histVer = 0;
    bool m_batch = false, m_batchDirty = false;
    Snap m_batchSnap;

    VehicleState *m_v;
    Config *m_cfg;
    ThemeManager *m_theme = nullptr;
    QJsonObject m_themeObj;
    QTimer m_timer;
    QString m_dir;
    QString m_user;          // the user's own preset (saved in config.json)
    double m_designAspect = 0;
    QString m_activeKey, m_activeName;
    bool m_sport = false;
    bool m_editing = false, m_dirty = false, m_snap = true;
    int m_addCounter = 0;
    bool m_previewSport = false, m_previewLayoutOn = false;
    QString m_previewLayoutKey, m_sportKeyApplied;
    bool m_styling = false;
    QString m_sessKey;
    QByteArray m_sessBackup;
    QJsonObject m_previewBackup;
    double m_wing = 0.30;
    QJsonObject m_car;
    QString m_stage = "grid";
    QVariantList m_presets;
    QHash<QString, QVariantList> m_regions;
};
