#pragma once
// Head Unit side of "USB transfer" (spec section "Theme package and USB transfer"):
// finds <stick>/E85/themes/*.e85theme, copies each package to <dataDir>/themes/, unpacks it for the
// theme loader and checks it loads. Exposed to QML as "Packages".
//
// Where it looks ("Import from storage"): every folder in E85_USB (separated by ':'), ~/e85os/usb (a pretend
// stick for PC testing, the FDC2 Studio's default export folder), /media/*, /media/*/*, /run/media/*/*, /mnt/*,
// the home folder and, on Android, the device's storage, SD card and USB sticks. In each of those it reads
// E85/themes, FDC2/themes, Download, Downloads, Download/E85/themes and Documents.

#include <QObject>
#include <QStringList>
#include <QVariantList>

class Config;
class LayoutManager;

class ThemeImporter : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList usbThemes READ usbThemes NOTIFY changed)   // { file, name, problem, key, installed }
    Q_PROPERTY(int usbCount READ usbCount NOTIFY changed)

public:
    ThemeImporter(Config *config, LayoutManager *layouts, QObject *parent = nullptr);

    static QStringList stickRoots();                      // folders that may hold E85/themes
    QVariantList usbThemes() const { return m_found; }
    int usbCount() const { return m_found.size(); }

    Q_INVOKABLE int scanUsb();                            // refresh usbThemes, returns how many were found
    // Imports every theme found. Returns a short report for the side menu, e.g. "2 themes imported".
    Q_INVOKABLE QString importUsb();
    // Imports one package file. Returns "" when it worked, otherwise the reason.
    Q_INVOKABLE QString importFile(const QString &path);
    // Browse: the storage places on this device ({name, path}), and one folder's sub-folders and theme files
    // ({name, path, dir}); hidden folders are left out.
    Q_INVOKABLE QVariantList storagePlaces() const;
    Q_INVOKABLE QVariantList browse(const QString &folder) const;
    // S3: imports one theme picked from the USB list and refreshes the Library.
    // Returns { ok, key, name, error } so the menu can show the new theme straight away.
    Q_INVOKABLE QVariantMap importTheme(const QString &path);

signals:
    void changed();
    void modelsAdded();         // the theme brought 3D models: the scene's lists are read again

private:
    static QString keyFor(const QString &id, const QString &name);
    Config *m_cfg;
    LayoutManager *m_layouts;
    QVariantList m_found;
};
