#include "studiobackend.h"

#include "config.h"
#include "e85core.h"
#include "layoutmanager.h"
#include "screenprofiles.h"
#include "thememanager.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QSaveFile>

namespace {
const int kMaxUndo = 50;

QJsonObject readJson(const QString &path, bool *ok)
{
    *ok = false;
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly))
        return QJsonObject();
    const QJsonDocument d = QJsonDocument::fromJson(f.readAll());
    *ok = d.isObject();
    return d.object();
}
} // namespace

StudioBackend::StudioBackend(E85Core &core, const QString &studioDataDir, const QString &headUnitDataDir, QObject *parent)
    : QObject(parent), m_core(core), m_studioDir(studioDataDir), m_huDir(headUnitDataDir)
{
    QDir().mkpath(libraryDir());
    QDir().mkpath(m_studioDir + "/autosave");
    connect(&m_autosaveTimer, &QTimer::timeout, this, &StudioBackend::autosave);
    m_autosaveTimer.start(20000);                   // autosave every 20 s while there are changes
    refresh();
    setStatus(m_autosaveTime.isEmpty() ? QStringLiteral("Open a theme from the Library, or convert an old one")
                                       : QString(QStringLiteral("Unsaved work from ") + m_autosaveTime + QStringLiteral(" can be restored (Restore unsaved work)")));
}

// ------------------------------------------------------------------ helpers

QString StudioBackend::libraryDir() const { return m_studioDir + "/library"; }
QString StudioBackend::autosaveFile() const { return m_studioDir + "/autosave/current.e85theme"; }

void StudioBackend::setStatus(const QString &s)
{
    if (s == m_status)
        return;
    m_status = s;
    emit statusChanged();
}

QString StudioBackend::profileId() const
{
    const QString id = m_doc.manifest.value("designed_for").toString();
    return m_core.profiles().has(id) ? id : ScreenProfiles::defaultId();
}

QVariantMap StudioBackend::profile() const { return m_core.profiles().get(profileId()); }

QString StudioBackend::vehicleId() const
{
    const QString id = m_doc.manifest.value("vehicle").toString();
    return id.isEmpty() ? VehicleProfiles::defaultId() : id;
}

QString StudioBackend::vehicleName() const
{
    const QVariantMap v = m_core.vehicles().get(vehicleId());
    return v.isEmpty() ? vehicleId() : v.value("name").toString();
}

QString StudioBackend::uniquePath(const QString &name, const QString &keepPath) const
{
    const QString base = libraryDir() + "/" + ThemePackage::slug(name);
    QString p = base + ".e85theme";
    for (int n = 2; QFileInfo::exists(p) && QFileInfo(p).absoluteFilePath() != QFileInfo(keepPath).absoluteFilePath(); ++n)
        p = base + "_" + QString::number(n) + ".e85theme";
    return p;
}

// ------------------------------------------------------------------ lists

void StudioBackend::refresh()
{
    m_library.clear();
    const QDir lib(libraryDir());
    for (const QFileInfo &fi : lib.entryInfoList(QStringList() << "*.e85theme", QDir::Files, QDir::Name)) {
        ThemeDoc d;
        QString err;
        QVariantMap m;
        m["file"] = fi.absoluteFilePath();
        m["modified"] = fi.lastModified().toString("d MMM yyyy HH:mm");
        if (ThemePackage::read(fi.absoluteFilePath(), &d, &err)) {
            m["name"] = d.name();
            const QVariantMap p = m_core.profiles().get(d.manifest.value("designed_for").toString());
            m["designedFor"] = p.isEmpty() ? d.manifest.value("designed_for").toString() : p.value("name").toString();
            m["problem"] = QString();
        } else {
            m["name"] = fi.completeBaseName();
            m["designedFor"] = QString();
            m["problem"] = err;
        }
        m_library << m;
    }

    // old themes: the Head Unit's layout files, plus the built-in ones it has not written out yet
    m_legacy.clear();
    QStringList keys;
    const QString lay = m_huDir + "/layouts";
    for (const QString &fn : QDir(lay).entryList(QStringList() << "*.json", QDir::Files, QDir::Name))
        keys << fn.left(fn.size() - 5);
    for (const QString &k : LayoutManager::builtinKeys())
        if (!keys.contains(k))
            keys << k;
    for (const QString &k : std::as_const(keys)) {
        if (k == canvasKey() || k.startsWith("pkg_"))
            continue;                               // the Studio's own canvas copy and imported v2 themes
        bool ok = false;
        QJsonObject o = readJson(lay + "/" + k + ".json", &ok);
        if (!ok)
            o = LayoutManager::builtinLayout(k);
        if (o.isEmpty())
            continue;
        m_legacy << QVariantMap{ { "key", k }, { "name", o.value("name").toString(k) } };
    }

    // USB sticks: the PC test folder, Windows drives other than C:, and Linux mount points
    m_usb.clear();
    m_usb << QVariantMap{ { "path", QString(QDir::homePath() + "/e85os/usb") }, { "label", QStringLiteral("PC test folder (~/e85os/usb)") } };
    for (const QFileInfo &fi : QDir("/mnt").entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name)) {
        const QString n = fi.fileName();
        if (n.size() == 1 && n != "c")
            m_usb << QVariantMap{ { "path", fi.absoluteFilePath() }, { "label", QStringLiteral("Drive %1: (%2)").arg(n.toUpper(), fi.absoluteFilePath()) } };
    }
    for (const QString &top : { QStringLiteral("/media"), QStringLiteral("/run/media") })
        for (const QFileInfo &u : QDir(top).entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot))
            for (const QFileInfo &fi : QDir(u.absoluteFilePath()).entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot))
                m_usb << QVariantMap{ { "path", fi.absoluteFilePath() }, { "label", QString(fi.fileName() + " (" + fi.absoluteFilePath() + ")") } };

    m_autosaveTime.clear();
    if (QFileInfo::exists(autosaveFile()))
        m_autosaveTime = QFileInfo(autosaveFile()).lastModified().toString("d MMM HH:mm");
    emit filesChanged();
}

// ------------------------------------------------------------------ open / convert

void StudioBackend::openDoc(const ThemeDoc &doc, const QString &path, const ThemeDoc &saved, const QString &msg)
{
    m_doc = doc;
    m_saved = saved;
    m_autosaved = ThemeDoc();
    m_path = path;
    m_undo.clear();
    m_redo.clear();
    if (!m_core.profiles().has(m_doc.manifest.value("designed_for").toString()))
        ThemePackage::updateSizes(&m_doc, m_core.profiles().get(ScreenProfiles::defaultId()));
    showOnCanvas();
    emit docChanged();
    setStatus(msg);
}

bool StudioBackend::openFile(const QString &path)
{
    ThemeDoc d;
    QString err;
    if (!ThemePackage::read(path, &d, &err)) {
        setStatus(QStringLiteral("Cannot open: ") + err);
        return false;
    }
    const QStringList p = ThemePackage::problems(d);
    if (!p.isEmpty()) {
        setStatus(QStringLiteral("Cannot open: ") + p.first());
        return false;
    }
    openDoc(d, path, d, QStringLiteral("Opened ") + d.name());
    return true;
}

ThemeDoc StudioBackend::convertLegacy(E85Core &core, const QJsonObject &layoutFile, const QString &key,
                                      const QString &profileId, const QString &author)
{
    ThemeManager *tm = &core.theme();
    ThemePackage::LegacySources src;
    src.themesDir = core.config().themesDir();
    src.presetBlock = [tm](const QString &k) { return tm->presetTheme(k); };
    src.shapes = [](const QJsonObject &o) { return LayoutManager::shapesFromJson(o); };
    QVariantMap prof = core.profiles().get(profileId);
    if (prof.isEmpty())
        prof = core.profiles().get(ScreenProfiles::defaultId());
    return ThemePackage::fromLegacy(layoutFile, key, src, prof, VehicleProfiles::defaultId(), author);
}

bool StudioBackend::openLegacy(const QString &key)
{
    bool ok = false;
    QJsonObject o = readJson(m_huDir + "/layouts/" + key + ".json", &ok);
    if (!ok)
        o = LayoutManager::builtinLayout(key);
    if (o.isEmpty()) {
        setStatus(QStringLiteral("Cannot read the old theme ") + key);
        return false;
    }
    const ThemeDoc d = convertLegacy(m_core, o, key, ScreenProfiles::defaultId(), QString());
    if (!ThemePackage::problems(d).isEmpty()) {
        setStatus(QStringLiteral("Cannot convert ") + key + ": " + ThemePackage::problems(d).first());
        return false;
    }
    openDoc(d, QString(), ThemeDoc(), QStringLiteral("Converted ") + d.name() + QStringLiteral(" - Save to keep it"));
    return true;
}

QString StudioBackend::convertFolder(E85Core &core, const QString &headUnitDataDir, const QString &outDir,
                                     bool overwrite, int *converted)
{
    int done = 0, skipped = 0, failed = 0;
    QDir().mkpath(outDir);
    const QString lay = headUnitDataDir + "/layouts";
    QStringList keys;
    for (const QString &fn : QDir(lay).entryList(QStringList() << "*.json", QDir::Files, QDir::Name))
        keys << fn.left(fn.size() - 5);
    for (const QString &k : LayoutManager::builtinKeys())
        if (!keys.contains(k))
            keys << k;
    for (const QString &k : std::as_const(keys)) {
        if (k == QLatin1String("studio_canvas") || k.startsWith("pkg_"))
            continue;
        bool ok = false;
        QJsonObject o = readJson(lay + "/" + k + ".json", &ok);
        if (!ok || o.value("widgets").toArray().isEmpty())
            o = LayoutManager::builtinLayout(k);
        if (o.isEmpty()) {
            ++failed;
            qWarning("Convert: %s cannot be read", qPrintable(k));
            continue;
        }
        const QString out = outDir + "/" + ThemePackage::slug(k) + ".e85theme";
        if (!overwrite && QFileInfo::exists(out)) {
            ++skipped;
            continue;
        }
        const ThemeDoc d = convertLegacy(core, o, k, ScreenProfiles::defaultId(), QString());
        QString err;
        const QStringList p = ThemePackage::problems(d);
        if (!p.isEmpty() || !ThemePackage::write(out, d, &err)) {
            ++failed;
            qWarning("Convert: %s failed: %s", qPrintable(k), qPrintable(p.isEmpty() ? err : p.first()));
            continue;
        }
        ++done;
        qInfo("Convert: %s -> %s", qPrintable(k), qPrintable(out));
    }
    if (converted)
        *converted = done;
    QString r = QStringLiteral("%1 converted").arg(done);
    if (skipped)
        r += QStringLiteral(", %1 already in the Library").arg(skipped);
    if (failed)
        r += QStringLiteral(", %1 failed (see the terminal)").arg(failed);
    return r;
}

QString StudioBackend::convertAll()
{
    const QString r = convertFolder(m_core, m_huDir, libraryDir(), false);
    refresh();
    setStatus(QStringLiteral("Old themes: ") + r);
    return r;
}

// ------------------------------------------------------------------ save / export

bool StudioBackend::save(const QString &previewFile)
{
    if (!hasDoc())
        return false;
    if (m_path.isEmpty())
        return saveAs(docName(), previewFile);
    if (!previewFile.isEmpty()) {
        QFile f(previewFile);
        if (f.open(QIODevice::ReadOnly))
            m_doc.files.insert("preview_" + profileId() + ".png", f.readAll());
    }
    m_doc.manifest.insert("modified", QDateTime::currentDateTime().toString(Qt::ISODate));
    QString err;
    if (!ThemePackage::write(m_path, m_doc, &err)) {
        setStatus(QStringLiteral("Not saved: ") + err);
        emit docChanged();
        return false;
    }
    m_saved = m_doc;
    clearAutosave();
    refresh();
    emit docChanged();
    setStatus(QStringLiteral("Saved ") + docName() + " (" + QFileInfo(m_path).fileName() + ")");
    return true;
}

bool StudioBackend::saveAs(const QString &name, const QString &previewFile)
{
    if (!hasDoc())
        return false;
    const QString n = name.trimmed().isEmpty() ? QStringLiteral("My theme") : name.trimmed();
    if (n != docName()) {
        ThemeDoc next = m_doc;
        next.manifest.insert("name", n);
        edit(next);
    }
    // a new file always gets its own id, so the Head Unit keeps it apart from the original
    m_doc.manifest.insert("id", ThemePackage::slug(n));
    m_path = uniquePath(n, QString());
    if (QFileInfo(m_path).completeBaseName() != ThemePackage::slug(n))
        m_doc.manifest.insert("id", QFileInfo(m_path).completeBaseName());
    return save(previewFile);
}

QString StudioBackend::exportTo(const QString &stickRoot)
{
    if (!hasDoc()) {
        setStatus(QStringLiteral("Export: open a theme first"));
        return status();
    }
    if (dirty() || m_path.isEmpty()) {
        setStatus(QStringLiteral("Export: save the theme first (Save, top right)"));
        return status();
    }
    const QString root = stickRoot.trimmed();
    if (root.isEmpty() || (!QDir(root).exists() && !root.startsWith(QDir::homePath() + "/e85os/usb"))) {
        setStatus(QStringLiteral("Export: that folder does not exist: ") + root);
        return status();
    }
    const QString dir = root + "/E85/themes";
    QDir().mkpath(dir);
    const QString out = dir + "/" + QFileInfo(m_path).fileName();
    QFile::remove(out);
    if (!QFile::copy(m_path, out)) {
        setStatus(QStringLiteral("Export failed: cannot write ") + dir);
        return status();
    }
    setStatus(QStringLiteral("Exported ") + docName() + QStringLiteral(" to ") + dir);
    return status();
}

// Adds the canvas picture to the saved file afterwards (saving never waits for the picture).
void StudioBackend::attachPreview(const QString &previewFile)
{
    if (!hasDoc() || m_path.isEmpty() || dirty())
        return;
    QFile f(previewFile);
    if (!f.open(QIODevice::ReadOnly))
        return;
    m_doc.files.insert("preview_" + profileId() + ".png", f.readAll());
    QString err;
    if (ThemePackage::write(m_path, m_doc, &err))
        m_saved = m_doc;
    else
        qWarning("Studio: preview not stored: %s", qPrintable(err));
    emit docChanged();
}

// ------------------------------------------------------------------ autosave

void StudioBackend::autosave()
{
    if (!dirty() || m_doc == m_autosaved)
        return;
    ThemeDoc d = m_doc;
    d.manifest.insert("autosave_of", m_path);          // where it belongs, for Restore
    QString err;
    if (ThemePackage::write(autosaveFile(), d, &err)) {
        m_autosaved = m_doc;
        qInfo("Studio: autosaved %s", qPrintable(docName()));
    } else {
        qWarning("Studio: autosave failed: %s", qPrintable(err));
    }
}

void StudioBackend::clearAutosave()
{
    QFile::remove(autosaveFile());
    m_autosaved = ThemeDoc();
}

void StudioBackend::restoreAutosave()
{
    ThemeDoc d;
    QString err;
    if (!ThemePackage::read(autosaveFile(), &d, &err)) {
        setStatus(QStringLiteral("Cannot restore: ") + err);
        return;
    }
    const QString path = d.manifest.value("autosave_of").toString();
    d.manifest.remove("autosave_of");
    ThemeDoc saved;
    if (!path.isEmpty())
        ThemePackage::read(path, &saved, &err);
    openDoc(d, path, saved, QStringLiteral("Restored unsaved work on ") + d.name() + QStringLiteral(" - Save to keep it"));
}

void StudioBackend::discardAutosave()
{
    clearAutosave();
    refresh();
    setStatus(QStringLiteral("Unsaved work thrown away"));
}

// ------------------------------------------------------------------ edits and undo

void StudioBackend::edit(const ThemeDoc &next)
{
    if (!hasDoc() || next == m_doc)
        return;
    m_undo.append(m_doc);
    while (m_undo.size() > kMaxUndo)
        m_undo.removeFirst();
    m_redo.clear();
    m_doc = next;
    showOnCanvas();
    emit docChanged();
}

void StudioBackend::undo()
{
    if (m_undo.isEmpty())
        return;
    m_redo.append(m_doc);
    m_doc = m_undo.takeLast();
    showOnCanvas();
    emit docChanged();
    setStatus(QStringLiteral("Undone"));
}

void StudioBackend::redo()
{
    if (m_redo.isEmpty())
        return;
    m_undo.append(m_doc);
    m_doc = m_redo.takeLast();
    showOnCanvas();
    emit docChanged();
    setStatus(QStringLiteral("Redone"));
}

void StudioBackend::setProfile(const QString &id)
{
    if (!hasDoc() || !m_core.profiles().has(id) || id == profileId())
        return;
    ThemeDoc next = m_doc;
    ThemePackage::updateSizes(&next, m_core.profiles().get(id));
    edit(next);
    setStatus(QStringLiteral("Canvas: ") + m_core.profiles().get(id).value("name").toString());
}

void StudioBackend::setVehicle(const QString &id)
{
    if (!hasDoc() || !m_core.vehicles().has(id) || id == vehicleId())
        return;
    ThemeDoc next = m_doc;
    next.manifest.insert("vehicle", id);
    edit(next);
}

void StudioBackend::setName(const QString &name)
{
    const QString n = name.trimmed();
    if (!hasDoc() || n.isEmpty() || n == docName())
        return;
    ThemeDoc next = m_doc;
    next.manifest.insert("name", n);
    edit(next);
}

void StudioBackend::setAuthor(const QString &author)
{
    if (!hasDoc() || author.trimmed() == docAuthor())
        return;
    ThemeDoc next = m_doc;
    next.manifest.insert("author", author.trimmed());
    edit(next);
}

// ------------------------------------------------------------------ canvas

void StudioBackend::showOnCanvas()
{
    if (!hasDoc())
        return;
    QString err;
    LayoutManager &lm = m_core.layouts();
    if (!ThemePackage::install(m_doc, canvasKey(), lm.layoutsDir(), m_core.config().themesDir(), &err)) {
        setStatus(QStringLiteral("Canvas cannot show this theme: ") + err);
        return;
    }
    lm.reloadAndSelect(canvasKey());
}
