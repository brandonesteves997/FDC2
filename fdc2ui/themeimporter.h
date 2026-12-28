// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// Head Unit side of "USB transfer" (spec section "Theme package and USB transfer"):
// finds <stick>/FDC2/themes/*.fdc2theme, copies each package to <dataDir>/themes/, unpacks it for the
// theme loader and checks it loads. Exposed to QML as "Packages".
//
// Where it looks ("Import from storage"): every folder in FDC2_USB (separated by ':'), ~/FDC2-data/usb (a pretend
// stick for PC testing, the FDC2 Studio's default export folder), /media/*, /media/*/*, /run/media/*/*, /mnt/*,
// and the home folder. In each of those it reads FDC2/themes, E85/themes (the name before December 2026), Download, Downloads, Download/FDC2/themes and Documents.

//
// On Android it looks nowhere: pick() opens Android's own file screen and the chosen files come back as copies
// (android/src/com/fdc2/cluster/FilePick.java), so FDC2 needs no permission to read the storage.
//
// Reading and unpacking theme files happens on a thread of its own, one job at a time, so the gauges keep moving
// (a 13 MB theme takes seconds on a small head unit). scan() and importTheme() return at once; changed() and
// importFinished() say when they are done. Everything the screen uses (Config, Layouts) is only touched on the
// main thread, after the files are in place.

#include <QHash>
#include <QObject>
#include <QStringList>
#include <QThreadPool>
#include <QTimer>
#include <QVariantList>

class Config;
class LayoutManager;

class ThemeImporter : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList usbThemes READ usbThemes NOTIFY changed)   // { file, name, problem, key, installed }
    Q_PROPERTY(int usbCount READ usbCount NOTIFY changed)
    Q_PROPERTY(bool scanning READ scanning NOTIFY busyChanged)          // looking for theme files
    Q_PROPERTY(bool importing READ importing NOTIFY busyChanged)        // bringing one in

public:
    ThemeImporter(Config *config, LayoutManager *layouts, QObject *parent = nullptr);
    ~ThemeImporter() override;

    static QStringList stickRoots();                      // folders that may hold FDC2/themes
    QVariantList usbThemes() const { return m_found; }
    int usbCount() const { return m_found.size(); }
    bool scanning() const { return m_scanning; }
    bool importing() const { return m_importing; }

    // Looks for theme files in the background; changed() when usbThemes is up to date.
    Q_INVOKABLE void scan();
    // Imports one theme file in the background, then importFinished({ ok, key, name, error }). False = one is
    // being imported already.
    Q_INVOKABLE bool importTheme(const QString &path);
    // Android: opens the device's own file screen; each file chosen is then imported. "" or the error text.
    Q_INVOKABLE QString pick();
    // Deletes a theme from the Library, and an imported one's pictures and stored copy with it.
    Q_INVOKABLE void removeTheme(const QString &key);
    // Browse: the storage places on this device ({name, path}), and one folder's sub-folders and theme files
    // ({name, path, dir}); hidden folders are left out.
    Q_INVOKABLE QVariantList storagePlaces() const;
    Q_INVOKABLE QVariantList browse(const QString &folder) const;

signals:
    void changed();
    void busyChanged();
    void nothingPicked();                               // the file screen closed without handing a file over
    void importStarted(const QString &file);            // a file chosen on the file screen
    void importFinished(const QVariantMap &result);     // result.left: how many of the chosen files are still to come
    void modelsAdded();         // the theme brought 3D models: the scene's lists are read again

private:
    struct Seen { qint64 size = 0, modified = 0; QVariantMap info; };   // a file read before, unless it changed
    static QString keyFor(const QString &id, const QString &name);
    static QVariantList readFolders(const QStringList &folders, const QString &layoutsDir, QHash<QString, Seen> *seen);
    static QVariantMap unpack(const QString &path, const QString &dataDir, const QString &layoutsDir,
                              const QString &packagesRoot);
    static QVariantList fromHelper(const QString &lines);
    void scanned(const QVariantList &found);
    void finishImport(QVariantMap result);
    void takePicked();
    void nextPicked();

    Config *m_cfg;
    LayoutManager *m_layouts;
    QVariantList m_found;
    bool m_scanning = false, m_importing = false;
    QHash<QString, Seen> m_seen;        // only touched by the worker thread
    QStringList m_picked;               // chosen on the file screen, still to be imported
    QTimer m_pickWait;                  // asks whether something was chosen yet
    QThreadPool m_worker;               // one thread: a scan and an import never run at the same time
};
