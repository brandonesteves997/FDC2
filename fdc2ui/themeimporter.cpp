// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "themeimporter.h"

#include <algorithm>

#include "config.h"
#include "layoutmanager.h"
#include "themepackage.h"
#include "fdc2core.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QRegularExpression>
#include <QSet>
#include <QVariantMap>
#ifdef Q_OS_ANDROID
#include <QCoreApplication>
#include <QJniObject>
#endif

ThemeImporter::ThemeImporter(Config *config, LayoutManager *layouts, QObject *parent)
    : QObject(parent), m_cfg(config), m_layouts(layouts)
{
    m_worker.setMaxThreadCount(1);
    m_pickWait.setInterval(300);
    connect(&m_pickWait, &QTimer::timeout, this, &ThemeImporter::takePicked);
#ifdef Q_OS_ANDROID
    QTimer::singleShot(4000, this, &ThemeImporter::takePicked);     // a small head unit can close FDC2 while its file screen is open
    // back in front: a theme file may have been opened with FDC2 in a file app
    if (auto *app = qobject_cast<QGuiApplication *>(QCoreApplication::instance()))
        connect(app, &QGuiApplication::applicationStateChanged, this, [this](Qt::ApplicationState s) { if (s == Qt::ApplicationActive) m_pickWait.start(); });
#endif
}

ThemeImporter::~ThemeImporter()
{
    m_worker.waitForDone();             // a theme being written is finished, never left half there
}

QStringList ThemeImporter::stickRoots()
{
    QStringList roots;
    for (const QString &p : qEnvironmentVariable("FDC2_USB").split(':', Qt::SkipEmptyParts))
        roots << p;
    roots << QDir::homePath() + "/FDC2-data/usb";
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
    return roots;
}

// Where theme files may be inside one storage root: the FDC2 Studio's export folder (FDC2/themes), and the
// usual places a downloaded or copied file lands.
static QStringList themeFolders(const QString &root)
{
    return { root + "/FDC2/themes", root + "/E85/themes", root + "/Download", root + "/Downloads",
             root + "/Download/FDC2/themes", root + "/Download/E85/themes", root + "/Documents" };
}

QVariantList ThemeImporter::storagePlaces() const
{
    QVariantList out;
    QSet<QString> seen;
    const QString home = QDir::homePath();
    for (const QString &root : stickRoots()) {
        const QFileInfo fi(root);
        if (!fi.isDir() || !fi.isReadable())
            continue;
        const QString path = fi.canonicalFilePath();
        if (path.isEmpty() || seen.contains(path))
            continue;
        seen.insert(path);
        QString name;
        if (path == QFileInfo(home).canonicalFilePath())
            name = QStringLiteral("This device (home folder)");
        else if (path.endsWith("/FDC2-data/usb"))
            name = QStringLiteral("Test stick (FDC2-data/usb)");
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
    for (const QFileInfo &fi : dir.entryInfoList(ThemePackage::fileFilters(), QDir::Files, QDir::Name | QDir::IgnoreCase))
        out << QVariantMap{{"name", fi.completeBaseName()}, {"path", fi.absoluteFilePath()}, {"dir", false}};
    return out;
}

void ThemeImporter::scan()
{
    if (m_scanning)
        return;
    m_scanning = true;
    emit busyChanged();
#ifdef Q_OS_ANDROID
    // FDC2 may not read the storage itself; its helper looks (VirtualDisplayService.java > themeFiles)
    m_worker.start([this] {
        QVariantList found = fromHelper(QJniObject::callStaticObjectMethod("com/fdc2/cluster/AppWindow", "themeFiles", "()Ljava/lang/String;").toString());
        QMetaObject::invokeMethod(this, [this, found] { scanned(found); }, Qt::QueuedConnection);
    });
    return;
#else
    if (qEnvironmentVariableIsSet("FDC2_FAKE_THEMES")) {            // desktop test only: the helper's answer
        scanned(fromHelper(qEnvironmentVariable("FDC2_FAKE_THEMES")));
        return;
    }
#endif
    QStringList folders;
    for (const QString &root : stickRoots())
        folders << themeFolders(root);
    const QString layoutsDir = m_layouts->layoutsDir();
    m_worker.start([this, folders, layoutsDir] {
        const QVariantList found = readFolders(folders, layoutsDir, &m_seen);
        QMetaObject::invokeMethod(this, [this, found] {
            scanned(found);
        }, Qt::QueuedConnection);
    });
}

void ThemeImporter::scanned(const QVariantList &found)
{
    m_found = found;
    m_scanning = false;
    emit busyChanged();
    emit changed();
}

// "path<tab>bytes<tab>changed (ms)" per line, newest first
QVariantList ThemeImporter::fromHelper(const QString &lines)
{
    QVariantList out;
    for (const QString &line : lines.split('\n', Qt::SkipEmptyParts)) {
        const QStringList f = line.split('\t');
        const QFileInfo fi(f.value(0));
        out << QVariantMap{ { "file", f.value(0) }, { "name", fi.completeBaseName().replace('_', ' ') }, { "problem", QString() }, { "installed", false },
                            { "changed", f.value(2).toLongLong() },
                            { "when", QDateTime::fromMSecsSinceEpoch(f.value(2).toLongLong()).toString(QStringLiteral("d MMM, HH:mm")) } };
    }
    std::stable_sort(out.begin(), out.end(), [](const QVariant &a, const QVariant &b) { return a.toMap().value("changed").toLongLong() > b.toMap().value("changed").toLongLong(); });
    return out;
}

// Worker thread.
QVariantList ThemeImporter::readFolders(const QStringList &folders, const QString &layoutsDir, QHash<QString, Seen> *seen)
{
    QVariantList out;
    QSet<QString> listed;
    for (const QString &folder : folders) {
        const QDir dir(folder);
        if (!dir.exists())
            continue;
        for (const QFileInfo &fi : dir.entryInfoList(ThemePackage::fileFilters(), QDir::Files, QDir::Name)) {
            const QString path = fi.canonicalFilePath();
            if (listed.contains(path))
                continue;
            listed.insert(path);
            const qint64 modified = fi.lastModified().toMSecsSinceEpoch();
            Seen &s = (*seen)[path];
            if (s.info.isEmpty() || s.size != fi.size() || s.modified != modified) {
                ThemeDoc doc;
                QString err;
                QVariantMap m;
                m["file"] = path;
                if (ThemePackage::read(path, &doc, &err)) {
                    m["name"] = doc.name();
                    m["key"] = keyFor(doc.id(), doc.name());
                    const QStringList p = ThemePackage::problems(doc);
                    m["problem"] = p.isEmpty() ? QString() : p.first();
                } else {
                    m["name"] = fi.completeBaseName();
                    m["problem"] = err;
                }
                s = Seen{ fi.size(), modified, m };
            }
            QVariantMap m = s.info;
            const QString key = m.value("key").toString();
            m["installed"] = !key.isEmpty() && QFileInfo::exists(layoutsDir + "/" + key + ".json");
            out << m;
        }
    }
    return out;
}

bool ThemeImporter::importTheme(const QString &path)
{
    if (m_importing)
        return false;
    m_importing = true;
    emit busyChanged();
    const QString dataDir = m_cfg->dataDir(), layoutsDir = m_layouts->layoutsDir(), packagesRoot = m_cfg->packagesRoot();
    m_worker.start([this, path, dataDir, layoutsDir, packagesRoot] {
        QString file = path;
#ifdef Q_OS_ANDROID
        if (path.startsWith(QLatin1String("/storage/"))) {          // one the helper found: it hands the file over
            QJniObject ctx = QNativeInterface::QAndroidApplication::context();
            file = QJniObject::callStaticObjectMethod("com/fdc2/cluster/FilePick", "fetch", "(Landroid/content/Context;Ljava/lang/String;)Ljava/lang/String;",
                                                      ctx.object(), QJniObject::fromString(path).object<jstring>()).toString();
            if (!file.startsWith('/')) {
                const QVariantMap bad{ { "ok", false }, { "file", path }, { "error", file.mid(file.indexOf('|') + 1) } };
                QMetaObject::invokeMethod(this, [this, bad] { finishImport(bad); }, Qt::QueuedConnection);
                return;
            }
        }
#endif
        const QVariantMap r = unpack(file, dataDir, layoutsDir, packagesRoot);
        QMetaObject::invokeMethod(this, [this, r] { finishImport(r); }, Qt::QueuedConnection);
    });
    return true;
}

QString ThemeImporter::pick()
{
    if (m_importing || !m_picked.isEmpty())
        return QStringLiteral("Still importing the last one");
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    const QString e = QJniObject::callStaticObjectMethod("com/fdc2/cluster/FilePick", "open",
        "(Landroid/content/Context;)Ljava/lang/String;", ctx.object()).toString();
    if (!e.isEmpty())
        return e;
#endif
    m_pickWait.start();
    return QString();
}

// "" = nothing chosen yet, "none", "error|why", or "ok" and one file per line
void ThemeImporter::takePicked()
{
#ifdef Q_OS_ANDROID
    const QString r = QJniObject::callStaticObjectMethod("com/fdc2/cluster/FilePick", "take", "()Ljava/lang/String;").toString();
#else
    const QString r = QString(qEnvironmentVariable("FDC2_FAKE_PICK", "none")).replace(';', '\n');       // desktop test only
#endif
    if (r.isEmpty())
        return;
    m_pickWait.stop();
    if (r == QLatin1String("idle"))
        return;
    if (r == QLatin1String("none")) {
        emit nothingPicked();
        return;
    }
    if (r.startsWith(QLatin1String("error|"))) {
        emit importFinished({ { "ok", false }, { "error", r.mid(6) }, { "left", 0 } });
        return;
    }
    m_picked = r.split('\n', Qt::SkipEmptyParts).mid(1);
    nextPicked();
}

void ThemeImporter::nextPicked()
{
    if (m_picked.isEmpty())
        return;
    const QString f = m_picked.takeFirst();
    emit importStarted(f);
    importTheme(f);
}

void ThemeImporter::removeTheme(const QString &key)
{
    m_layouts->deleteLayout(key);                    // first: the screen moves to another theme if this one is showing
    static const QRegularExpression ours(QStringLiteral("^pkg_[A-Za-z0-9_-]+$"));
    if (!ours.match(key).hasMatch() || QFileInfo::exists(m_layouts->layoutsDir() + "/" + key + ".json"))
        return;
    const QString pictures = m_cfg->packagesRoot() + "/packages/" + key, copy = m_cfg->dataDir() + "/themes/" + key + ".fdc2theme";
    m_worker.start([pictures, copy] {
        QFile::remove(copy);
        QFile::remove(QString(copy).replace(QStringLiteral(".fdc2theme"), QStringLiteral(".e85theme")));     // copied before December 2026
        QDir(pictures).removeRecursively();
    });
    for (QVariant &v : m_found) {
        QVariantMap m = v.toMap();
        if (m.value("key").toString() == key) {
            m["installed"] = false;
            v = m;
        }
    }
    emit changed();
}

// Worker thread: files only. Returns { ok, key, name, error, models, file }.
QVariantMap ThemeImporter::unpack(const QString &path, const QString &dataDir, const QString &layoutsDir,
                                  const QString &packagesRoot)
{
    QVariantMap r{ { "ok", false }, { "file", path } };
    ThemeDoc doc;
    QString err;
    if (!ThemePackage::read(path, &doc, &err)) {
        r["error"] = err;
        return r;
    }
    const QString key = keyFor(doc.id(), doc.name());
    r["name"] = doc.name();
    r["key"] = key;
    // it must have items the Head Unit knows: checked before anything is written
    int shown = 0;
    for (const QVariant &v : LayoutManager::shapesFromJson(ThemePackage::toLegacy(doc, QString())))
        if (v.toMap().value("region").toString() != "viewport")    // the grid's CarPlay area is always there
            ++shown;
    const QStringList problems = ThemePackage::problems(doc);
    if (!problems.isEmpty() || shown == 0) {
        r["error"] = problems.isEmpty() ? QStringLiteral("none of its items can be shown by this Head Unit") : problems.first();
        return r;
    }
    // keep a copy of the package itself in <data>/themes (spec: import copies them to /data/themes/)
    const QString store = dataDir + "/themes";
    QDir().mkpath(store);
    const QString copy = store + "/" + key + ".fdc2theme";
    if (QFileInfo(path).canonicalFilePath() != QFileInfo(copy).canonicalFilePath()) {
        QFile::remove(copy);
        if (!QFile::copy(path, copy)) {
            r["error"] = QStringLiteral("cannot copy it to ") + store;
            return r;
        }
    }
    if (!ThemePackage::install(doc, key, layoutsDir, packagesRoot, &err)) {
        r["error"] = err;
        return r;
    }
    // the 3D models its Model widgets use, when this device does not have them yet
    r["models"] = ThemePackage::installModels(doc, FDC2Core::modelsDir(dataDir)) + ThemePackage::installCode(doc, FDC2Core::codeDir(dataDir), true);
    r["ok"] = true;
    return r;
}

void ThemeImporter::finishImport(QVariantMap r)
{
    const QString key = r.value("key").toString();
    if (r.value("ok").toBool()) {
        if (r.value("models").toInt() > 0) {
            qInfo("Import: added the theme's 3D models");
            emit modelsAdded();
        }
        // a theme removed from the Library earlier stays hidden unless it is brought back here
        QStringList hidden = m_cfg->hiddenLayouts();
        if (hidden.removeAll(key) > 0)
            m_cfg->setHiddenLayouts(hidden);
        m_layouts->rescan();
        for (QVariant &v : m_found) {                // the list now shows it as in the car
            QVariantMap m = v.toMap();
            if (m.value("key").toString() == key) {
                m["installed"] = true;
                v = m;
            }
        }
        emit changed();
        qInfo("Import: %s -> %s", qPrintable(r.value("file").toString()), qPrintable(key));
    } else {
        qWarning("Import: %s: %s", qPrintable(r.value("file").toString()), qPrintable(r.value("error").toString()));
    }
    const QString file = r.value("file").toString();
    if (file.contains(QLatin1String("/cache/picked/")))
        m_worker.start([file] { QFile::remove(file); });         // the copy the file screen made
    m_importing = false;
    r["left"] = int(m_picked.size());
    emit busyChanged();
    emit importFinished(r);
    nextPicked();
}

QString ThemeImporter::keyFor(const QString &id, const QString &name)
{
    return "pkg_" + ThemePackage::slug(id.isEmpty() ? name : id);
}
