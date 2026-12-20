#include "themeimporter.h"

#include "applauncher.h"
#include "config.h"
#include "layoutmanager.h"
#include "themepackage.h"
#include "e85core.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSet>
#include <QVariantMap>

ThemeImporter::ThemeImporter(Config *config, LayoutManager *layouts, QObject *parent)
    : QObject(parent), m_cfg(config), m_layouts(layouts)
{
}

QStringList ThemeImporter::stickRoots()
{
    QStringList roots;
    for (const QString &p : qEnvironmentVariable("E85_USB").split(':', Qt::SkipEmptyParts))
        roots << p;
    roots << QDir::homePath() + "/e85os/usb";
    auto children = [](const QString &dir) {
        QStringList out;
        for (const QFileInfo &fi : QDir(dir).entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot))
            out << fi.absoluteFilePath();
        return out;
    };
    for (const QString &m : children("/media")) {
        roots << m;
        roots << children(m);
    }
    for (const QString &u : children("/run/media"))
        roots << children(u);
    roots << children("/mnt");
    roots << QDir::homePath();                        // this device's own storage (Downloads and so on)
    roots << AppLauncher::storageRoots();             // Android: internal storage, SD card, USB sticks
    return roots;
}

// Where theme files may be inside one storage root: the FDC2 Studio's export folder (E85/themes), and the
// usual places a downloaded or copied file lands.
static QStringList themeFolders(const QString &root)
{
    return { root + "/E85/themes", root + "/FDC2/themes", root + "/Download", root + "/Downloads",
             root + "/Download/E85/themes", root + "/Documents" };
}

QVariantList ThemeImporter::storagePlaces() const
{
    QVariantList out;
    QSet<QString> seen;
    const QString home = QDir::homePath();
#ifdef Q_OS_ANDROID
    QStringList roots = AppLauncher::storageRoots();     // Android: internal storage, SD card, USB sticks only
    for (const QString &p : qEnvironmentVariable("E85_USB").split(':', Qt::SkipEmptyParts))
        roots << p;
#else
    const QStringList roots = stickRoots();
#endif
    for (const QString &root : roots) {
        const QFileInfo fi(root);
        if (!fi.isDir() || !fi.isReadable())
            continue;
        const QString path = fi.canonicalFilePath();
        if (path.isEmpty() || seen.contains(path))
            continue;
        seen.insert(path);
        QString name;
        if (path == "/storage/emulated/0" || path.startsWith("/storage/emulated/"))
            name = QStringLiteral("Internal storage");
        else if (path.startsWith("/storage/"))
            name = QStringLiteral("SD card or USB (%1)").arg(fi.fileName());
        else if (path == QFileInfo(home).canonicalFilePath())
            name = QStringLiteral("This device (home folder)");
        else if (path.endsWith("/e85os/usb"))
            name = QStringLiteral("Test stick (e85os/usb)");
        else
            name = QStringLiteral("USB: %1").arg(fi.fileName());
        out << QVariantMap{{"name", name}, {"path", path}};
    }
    return out;
}

QVariantList ThemeImporter::browse(const QString &folder) const
{
    QVariantList out;
    const QDir dir(folder);
    for (const QFileInfo &fi : dir.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name | QDir::IgnoreCase)) {
        if (fi.fileName().startsWith('.') || !fi.isReadable())
            continue;
        out << QVariantMap{{"name", fi.fileName()}, {"path", fi.absoluteFilePath()}, {"dir", true}};
    }
    for (const QFileInfo &fi : dir.entryInfoList(QStringList() << "*.e85theme", QDir::Files, QDir::Name | QDir::IgnoreCase))
        out << QVariantMap{{"name", fi.completeBaseName()}, {"path", fi.absoluteFilePath()}, {"dir", false}};
    return out;
}

int ThemeImporter::scanUsb()
{
    m_found.clear();
    QSet<QString> seen;
    QStringList folders;
    for (const QString &root : stickRoots())
        folders << themeFolders(root);
    for (const QString &folder : folders) {
        const QDir dir(folder);
        if (!dir.exists())
            continue;
        for (const QFileInfo &fi : dir.entryInfoList(QStringList() << "*.e85theme", QDir::Files, QDir::Name)) {
            const QString path = fi.canonicalFilePath();
            if (seen.contains(path))
                continue;
            seen.insert(path);
            ThemeDoc doc;
            QString err;
            QVariantMap m;
            m["file"] = path;
            if (ThemePackage::read(path, &doc, &err)) {
                m["name"] = doc.name();
                m["key"] = keyFor(doc.id(), doc.name());
                m["installed"] = QFileInfo::exists(m_layouts->layoutsDir() + "/" + m["key"].toString() + ".json");
                const QStringList p = ThemePackage::problems(doc);
                m["problem"] = p.isEmpty() ? QString() : p.first();
            } else {
                m["name"] = fi.completeBaseName();
                m["problem"] = err;
            }
            m_found << m;
        }
    }
    emit changed();
    return m_found.size();
}

QString ThemeImporter::importFile(const QString &path)
{
    ThemeDoc doc;
    QString err;
    if (!ThemePackage::read(path, &doc, &err))
        return err;
    const QString key = keyFor(doc.id(), doc.name());
    // keep a copy of the package itself in <data>/themes (spec: import copies them to /data/themes/)
    const QString store = m_cfg->dataDir() + "/themes";
    QDir().mkpath(store);
    const QString copy = store + "/" + key + ".e85theme";
    if (QFileInfo(path).canonicalFilePath() != QFileInfo(copy).canonicalFilePath()) {
        QFile::remove(copy);
        if (!QFile::copy(path, copy))
            return QStringLiteral("cannot copy it to ") + store;
    }
    if (!ThemePackage::install(doc, key, m_layouts->layoutsDir(), m_cfg->packagesRoot(), &err))
        return err;
    // the 3D models its Model widgets use, when this device does not have them yet
    if (ThemePackage::installModels(doc, E85Core::modelsDir(m_cfg->dataDir())) > 0) {
        qInfo("Import: added the theme's 3D models");
        emit modelsAdded();
    }
    // check it loads: the unpacked layout file must have items the Head Unit knows
    int shown = 0;
    for (const QVariant &v : LayoutManager::shapesFromJson(ThemePackage::toLegacy(doc, QString())))
        if (v.toMap().value("region").toString() != "viewport")    // the grid's CarPlay area is always there
            ++shown;
    if (shown == 0)
        return QStringLiteral("none of its items can be shown by this Head Unit");
    // a theme removed from the Library earlier stays hidden unless it is brought back here
    QStringList hidden = m_cfg->hiddenLayouts();
    if (hidden.removeAll(key) > 0)
        m_cfg->setHiddenLayouts(hidden);
    qInfo("Import: %s -> %s", qPrintable(path), qPrintable(key));
    return QString();
}

QString ThemeImporter::keyFor(const QString &id, const QString &name)
{
    return "pkg_" + ThemePackage::slug(id.isEmpty() ? name : id);
}

QVariantMap ThemeImporter::importTheme(const QString &path)
{
    QVariantMap r;
    ThemeDoc doc;
    QString err;
    if (!ThemePackage::read(path, &doc, &err)) {
        r["ok"] = false;
        r["error"] = err;
        return r;
    }
    r["name"] = doc.name();
    r["key"] = keyFor(doc.id(), doc.name());
    const QString why = importFile(path);
    r["ok"] = why.isEmpty();
    r["error"] = why;
    if (why.isEmpty()) {
        m_layouts->rescan();
        scanUsb();                                   // the list now shows it as in the car
    } else {
        qWarning("Import: %s: %s", qPrintable(path), qPrintable(why));
    }
    return r;
}

QString ThemeImporter::importUsb()
{
    if (scanUsb() == 0)
        return QStringLiteral("No theme files found on this device or a USB stick");
    int ok = 0;
    QStringList failed;
    for (const QVariant &v : std::as_const(m_found)) {
        const QVariantMap m = v.toMap();
        const QString why = importFile(m.value("file").toString());
        if (why.isEmpty())
            ++ok;
        else
            failed << m.value("name").toString() + ": " + why;
    }
    const QString active = m_layouts->activeKey();
    m_layouts->rescan();
    if (active.startsWith("pkg_"))
        m_layouts->select(active);                  // the theme on screen was replaced: show the new copy
    QString r = QStringLiteral("%1 theme%2 imported").arg(ok).arg(ok == 1 ? QString() : QStringLiteral("s"));
    if (!failed.isEmpty()) {
        r += QStringLiteral(", %1 failed - ").arg(failed.size()) + failed.first();
        if (r.size() > 120)                         // banners stay short (UI standards: 120 characters)
            r = r.left(117) + "...";
        qWarning("Import: %s", qPrintable(failed.join(" | ")));
    }
    return r;
}
