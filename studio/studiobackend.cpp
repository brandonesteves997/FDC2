#include <QCoreApplication>
#include <QProcess>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QTemporaryDir>
#include "studiobackend.h"

#include "config.h"
#include "e85core.h"
#include "layoutmanager.h"
#include "screenprofiles.h"
#include "studiochecks.h"
#include "thememanager.h"

#include <QDateTime>
#include <QMap>
#include <QImage>
#include <QQuickItem>
#include <QQuickWindow>
#include <QColor>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QPair>
#include <QSaveFile>
#include <QTextStream>
#ifdef E85_HAVE_WIDGETS
#include <QFileDialog>
#endif
#include <QJsonObject>
#include <QUrl>
#include <QtGlobal>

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
const QStringList kPartFolders{ "themes", "colour palettes", "faces", "needles", "rings", "patterns", "pictures", "shapes", "widgets",
                                "artwork" };
const QStringList kSceneFolders{ "model", "ground", "edging", "prop", "fx" };   // inside widgets/models
const QStringList kWidgetFolders{ "models", "gsensor", "visualiser" };          // S3v: inside widgets, one per widget
QJsonObject readSettings(const QString &dir)
{
    QFile f(dir + "/settings.json");
    if (!f.open(QIODevice::ReadOnly))
        return QJsonObject();
    return QJsonDocument::fromJson(f.readAll()).object();
}
void writeSettings(const QString &dir, const QJsonObject &o)
{
    QSaveFile f(dir + "/settings.json");
    if (f.open(QIODevice::WriteOnly)) { f.write(QJsonDocument(o).toJson()); f.commit(); }
}
} // namespace

StudioBackend::StudioBackend(E85Core &core, const QString &studioDataDir, const QString &headUnitDataDir, QObject *parent)
    : QObject(parent), m_core(core), m_studioDir(studioDataDir), m_huDir(headUnitDataDir)
{
    // S3g: the themes and parts folder (chosen in File, remembered); themes are read from there, none are built in
    QDir().mkpath(m_studioDir);
    m_libRoot = libraryRootFor(m_studioDir);
    QDir().mkpath(m_libRoot);
    ensureLibraryFolders();
    {   // themes saved in the Studio's old private Library come along once
        QJsonObject st = readSettings(m_studioDir);
        if (!st.value("old_library_moved").toBool()) {
            for (const QFileInfo &fi : QDir(m_studioDir + "/library").entryInfoList(QStringList() << "*.e85theme", QDir::Files))
                if (!QFileInfo::exists(libraryDir() + "/" + fi.fileName()))
                    QFile::copy(fi.absoluteFilePath(), libraryDir() + "/" + fi.fileName());
            st["old_library_moved"] = true;
            writeSettings(m_studioDir, st);
        }
    }
    // S3g: the one theme that comes with the build: put back in the themes folder whenever it is missing
    {
        const QString std = libraryDir() + QStringLiteral("/standard.e85theme");
        if (!QFileInfo::exists(std)) {
            const QJsonObject o = LayoutManager::builtinLayout(QStringLiteral("bmw_cluster"));
            if (!o.isEmpty()) {
                ThemeDoc d = convertLegacy(m_core, o, QStringLiteral("standard"), ScreenProfiles::defaultId(), QString());
                d.manifest.insert("name", QStringLiteral("Standard"));
                QString err;
                if (!ThemePackage::write(std, d, &err))
                    qWarning("Studio: the Standard theme could not be written: %s", qPrintable(err));
            }
        }
    }
    QDir().mkpath(m_studioDir + "/autosave");
    loadCustomShapes();                                   // S3e
    rescanAssets();
    m_core.vehicles().setFollowTheme(false);             // S3e: the Studio shows the car picked in File > Car, not a saved copy
    connect(&m_autosaveTimer, &QTimer::timeout, this, &StudioBackend::autosave);
    // S3: shownProfile follows the open theme, but only says so when the screen really changes (not on every edit)
    connect(this, &StudioBackend::docChanged, this, [this] {
        const QString id = shownProfile().value("id").toString();
        if (id != m_shownId) { m_shownId = id; emit previewChanged(); }
    });
    m_autosaveTimer.start(20000);                   // autosave every 20 s while there are changes
    // S2: the shared editor changes the canvas theme; read it back shortly after it stops changing
    m_syncTimer.setSingleShot(true);
    m_syncTimer.setInterval(350);
    connect(&m_syncTimer, &QTimer::timeout, this, &StudioBackend::syncFromCanvas);
    LayoutManager *lm = &m_core.layouts();
    connect(lm, &LayoutManager::changed, this, [this] { if (!m_applying) m_syncTimer.start(); });
    connect(lm, &LayoutManager::themeDataChanged, this, [this] { if (!m_applying) m_syncTimer.start(); });
    refresh();
    // S3g: built-in themes are no longer brought into the Library: themes come only from the themes folder
    if (!m_autosaveTime.isEmpty())
        setStatus(QString(QStringLiteral("Unsaved work from ") + m_autosaveTime + QStringLiteral(" can be restored (Restore unsaved work)")));
    else
        setStatus(QStringLiteral("Themes from ") + libraryDir() + QStringLiteral(" - open one, or start a new one"));
}

// S2: old step 18/19 themes go straight into the Library, once each. A theme deleted from the Library later
// does not come back (studio-data/converted.json remembers what was brought in).
int StudioBackend::importOldThemes()
{
    const QString listFile = m_studioDir + "/converted.json";
    QStringList done;
    {
        bool ok = false;
        QFile f(listFile);
        if (f.open(QIODevice::ReadOnly)) {
            const QJsonDocument d = QJsonDocument::fromJson(f.readAll());
            ok = d.isArray();
            for (const QJsonValue &v : d.array())
                done << v.toString();
        }
        Q_UNUSED(ok);
    }
    int added = 0;
    bool changed = false;
    for (const QVariant &v : std::as_const(m_legacy)) {
        const QString key = v.toMap().value("key").toString();
        if (key.isEmpty() || done.contains(key))
            continue;
        done << key;
        changed = true;
        const QString out = libraryDir() + "/" + ThemePackage::slug(key) + ".e85theme";
        if (QFileInfo::exists(out))
            continue;                               // already converted by hand in S1
        bool ok = false;
        QJsonObject o = readJson(m_huDir + "/layouts/" + key + ".json", &ok);
        if (!ok || o.value("widgets").toArray().isEmpty())
            o = LayoutManager::builtinLayout(key);
        if (o.isEmpty())
            continue;
        const ThemeDoc d = convertLegacy(m_core, o, key, ScreenProfiles::defaultId(), QString());
        QString err;
        if (!ThemePackage::problems(d).isEmpty() || !ThemePackage::write(out, d, &err)) {
            qWarning("Studio: old theme %s not added: %s", qPrintable(key), qPrintable(err));
            continue;
        }
        ++added;
    }
    if (changed) {
        QJsonArray a;
        for (const QString &k : std::as_const(done))
            a.append(k);
        QSaveFile f(listFile);
        if (f.open(QIODevice::WriteOnly)) {
            f.write(QJsonDocument(a).toJson());
            f.commit();
        }
    }
    if (added > 0)
        refresh();
    return added;
}

// ------------------------------------------------------------------ helpers

QString StudioBackend::libraryDir() const { return m_libRoot + "/themes"; }       // S3g: the themes folder

// ------------------------------------------------------------------ S3g: themes and parts folder

// Where the folder is when none was chosen: E85_LIBRARY, else the owner's "Downloads/FDC2" folder on the Windows
// side of WSL, else "FDC2" in the home folder. A "Downloads/z4 headunit" folder (its name before FDC2) is renamed.
QString StudioBackend::defaultLibraryRoot()
{
    const QString env = qEnvironmentVariable("E85_LIBRARY");
    if (!env.isEmpty())
        return env;
#ifdef Q_OS_WIN
    // The Windows app: Downloads\FDC2 when it is there (the folder the Studio has always used), else Documents\FDC2.
    const QString dl = QStandardPaths::writableLocation(QStandardPaths::DownloadLocation);
    if (!dl.isEmpty()) {
        if (QFileInfo(dl + "/FDC2").isDir())
            return dl + "/FDC2";
        if (QFileInfo(dl + "/z4 headunit").isDir())
            return QDir().rename(dl + "/z4 headunit", dl + "/FDC2") ? dl + "/FDC2" : dl + "/z4 headunit";
    }
    const QString docs = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation);
    return (docs.isEmpty() ? QDir::homePath() : docs) + "/FDC2";
#endif
    for (const QFileInfo &u : QDir("/mnt/c/Users").entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name)) {
        const QString p = u.absoluteFilePath() + "/Downloads/FDC2";
        if (QFileInfo(p).isDir())
            return p;
        const QString old = u.absoluteFilePath() + "/Downloads/z4 headunit";
        if (QFileInfo(old).isDir())
            return QDir().rename(old, p) ? p : old;
    }
    return QDir::homePath() + "/FDC2";
}

// A guide from the Studio (:/readmes/<name>.txt) written to a file in the folder: when it is missing, or when it is
// an older edition (its first line differs from the Studio's). The first line names the folder and the edition.
static void writeGuide(const QString &resName, const QString &dst)
{
    QFile src(":/readmes/" + resName + ".txt");
    if (!src.open(QIODevice::ReadOnly))
        return;
    const QByteArray want = src.readAll();
    QFile cur(dst);
    if (cur.open(QIODevice::ReadOnly)) {
        const QByteArray have = cur.readLine();
        cur.close();
        if (have.trimmed() == want.left(want.indexOf('\n')).trimmed())
            return;                                  // already this edition
    }
    QFile out(dst);
    if (out.open(QIODevice::WriteOnly | QIODevice::Truncate))
        out.write(want);
}

// every folder exists and has its README (what it is and how to make your own), the top of the folder has a README
// on what each folder is and BUILD_SPEC.txt (making your own themes and parts, step by step)
void StudioBackend::ensureLibraryFolders()
{
    for (const QString &k : kPartFolders) {
        QDir().mkpath(m_libRoot + "/" + k);
        writeGuide(QString(k).replace(' ', '_'), m_libRoot + "/" + k + "/README.txt");
    }
    E85Core::seedSceneFolders(m_libRoot);          // the road, kerbs, lamp post, tree and the solid Z4, given once
    E85Core::seedArtwork(m_libRoot);               // the built-in dial artwork sets, given once
    for (const QString &k : kWidgetFolders)          // S3v: widgets/models, gsensor, visualiser: each with its README
        writeGuide("widget_" + k, E85Core::widgetsDir(m_libRoot) + "/" + k + "/README.txt");
    for (const QString &k : kSceneFolders)          // widgets/models/model, ground, edging, prop: each with its own README
        writeGuide("scene_" + k, E85Core::modelsDir(m_libRoot) + "/" + k + "/README.txt");
    writeGuide("top", m_libRoot + "/README.txt");
    writeGuide("build_spec", m_libRoot + "/BUILD_SPEC.txt");
    writeGuide("start_up", m_libRoot + "/START_UP.txt");   // how to start FDC2 on Ubuntu, until there is an app
}

QString StudioBackend::libraryRootFor(const QString &studioDir)
{
    const QString r = readSettings(studioDir).value("library_root").toString();
    if (!r.isEmpty() && !QFileInfo(r).isDir() && r.endsWith(QLatin1String("/z4 headunit"))) {   // renamed to FDC2
        const QString renamed = QFileInfo(r).absolutePath() + "/FDC2";
        if (QFileInfo(renamed).isDir())
            return renamed;
    }
    return r.isEmpty() ? defaultLibraryRoot() : r;
}

bool StudioBackend::setLibraryRoot(const QString &path)
{
    QString p = QDir::cleanPath(path.trimmed());
    if (p.startsWith("file://"))
        p = QUrl(p).toLocalFile();
    if (p.isEmpty() || !QDir().mkpath(p)) {
        setStatus(QStringLiteral("Cannot use that folder: ") + path);
        return false;
    }
    m_libRoot = p;
    QJsonObject o = readSettings(m_studioDir);
    o["library_root"] = p;
    writeSettings(m_studioDir, o);
    ensureLibraryFolders();
    loadCustomShapes();
    refresh();
    rescanAssets();
    setStatus(QStringLiteral("Themes and parts folder: ") + p);
    return true;
}

void StudioBackend::rescanAssets()
{
    m_assets.clear();
    const QStringList exts{ "svg", "png", "jpg", "jpeg" };
    for (const QString &k : kPartFolders) {
        if (k == QLatin1String("themes") || k == QLatin1String("shapes") || k == QLatin1String("colour palettes"))
            continue;
        QVariantList l;
        for (const QFileInfo &fi : QDir(m_libRoot + "/" + k).entryInfoList(QDir::Files, QDir::Name))
            if (exts.contains(fi.suffix().toLower()))
                l << QVariantMap{ { "name", fi.completeBaseName() }, { "file", fi.absoluteFilePath() },
                                  { "url", QString::fromUtf8(QUrl::fromLocalFile(fi.absoluteFilePath()).toEncoded()) } };
        m_assets.insert(k, l);
    }
    emit filesChanged();
}

QString StudioBackend::useAsset(const QString &kind, const QString &file, const QString &itemId)
{
    if (!hasDoc())
        return QString();
    if (m_syncTimer.isActive()) { m_syncTimer.stop(); syncFromCanvas(); }   // keep edits not read back from the canvas yet
    QString f = file;
    if (f.startsWith("file://"))
        f = QUrl(f).toLocalFile();
    const QString ext = QFileInfo(f).suffix().toLower();
    if (!QStringList{ "svg", "png", "jpg", "jpeg" }.contains(ext)) {
        setStatus(QStringLiteral("Use an SVG, PNG or JPG picture"));
        return QString();
    }
    QFile in(f);
    if (!in.open(QIODevice::ReadOnly) || in.size() > 8 * 1024 * 1024) {
        setStatus(QStringLiteral("Cannot read ") + f + QStringLiteral(" (pictures up to 8 MB)"));
        return QString();
    }
    const QByteArray bytes = in.readAll();
    QString folder, base;
    if (kind == QLatin1String("face")) { folder = "dials"; base = "item_" + ThemePackage::slug(itemId); }
    else if (kind == QLatin1String("needle")) { folder = "needles"; base = "item_" + ThemePackage::slug(itemId); }
    else if (kind == QLatin1String("ring") || kind == QLatin1String("pattern")) { folder = "dials"; base = "item_" + ThemePackage::slug(itemId) + "_" + kind; }
    else { folder = "pictures"; base = ThemePackage::slug(QFileInfo(f).completeBaseName()); if (base.isEmpty()) base = "picture"; }
    ThemeDoc next = m_doc;
    for (auto it = next.files.begin(); it != next.files.end();) {           // one picture per face / needle
        const QString n = it.key();
        if ((kind != QLatin1String("picture")) && n.startsWith("art/" + folder + "/" + base + "."))
            it = next.files.erase(it);
        else
            ++it;
    }
    next.files.insert("art/" + folder + "/" + base + "." + ext, bytes);
    edit(next);
    setStatus(QStringLiteral("Added ") + QFileInfo(f).fileName() + QStringLiteral(" to the theme"));
    return base;
}

bool StudioBackend::canBrowse() const
{
#ifdef E85_HAVE_WIDGETS
    return true;
#else
    return false;
#endif
}

QString StudioBackend::addCarModel()
{
    return addSceneModel(QStringLiteral("model"));
}

// The Python that converts a Blender .glb. The Windows installer ships its own (the "python" folder next to the app,
// with numpy), so nothing else has to be installed; otherwise python3 (Linux) or python (Windows) on the PATH.
static QString converterPython()
{
#ifdef Q_OS_WIN
    const QString bundled = QCoreApplication::applicationDirPath() + QStringLiteral("/python/python.exe");
    return QFileInfo::exists(bundled) ? bundled : QStringLiteral("python");
#else
    return QStringLiteral("python3");
#endif
}

static QString pythonMissingText()
{
#ifdef Q_OS_WIN
    return QStringLiteral("Not added: the 3D converter is missing. Run the FDC2 Studio installer again and tick \"3D model upload\"");
#else
    return QStringLiteral("Not added: python3 is needed to convert the file (sudo apt install python3 python3-numpy)");
#endif
}

static QString numpyMissingText()
{
#ifdef Q_OS_WIN
    return QStringLiteral("Not added: numpy is missing from the 3D converter. Run the FDC2 Studio installer again and tick \"3D model upload\"");
#else
    return QStringLiteral("python3-numpy is needed (sudo apt install python3-numpy)");
#endif
}

// Upload a Blender .glb as a model, ground, edging, prop or fx: converted into its folder (needs python3 with numpy).
// Returns the new item's id ("folder:<name>"), or "" when nothing was added.
QString StudioBackend::addSceneModel(const QString &kind)
{
#ifdef E85_HAVE_WIDGETS
    static const QMap<QString, QString> folders{ { "model", "widgets/models/model" }, { "ground", "widgets/models/ground" }, { "edging", "widgets/models/edging" }, { "prop", "widgets/models/prop" }, { "fx", "widgets/models/fx" } };
    static const QMap<QString, QString> words{ { "model", "model" }, { "ground", "ground" }, { "edging", "edging" }, { "prop", "prop" }, { "fx", "effect" } };
    if (!folders.contains(kind))
        return QString();
    const QString f = QFileDialog::getOpenFileName(nullptr, QStringLiteral("Upload a ") + words.value(kind),
        QFileInfo(m_libRoot).absolutePath(), QStringLiteral("Blender export (*.glb)"));
    if (f.isEmpty())
        return QString();
    const QString name = QFileInfo(f).completeBaseName();
    QString folder = name.toLower();
    for (QChar &c : folder)
        if (!c.isLetterOrNumber())
            c = QLatin1Char('_');
    const QString dst = m_libRoot + "/" + folders.value(kind) + "/" + folder;
    if (QFileInfo::exists(dst)) {
        setStatus(QStringLiteral("There is already a ") + words.value(kind) + QStringLiteral(" folder called ") + folder);
        return QString();
    }
    QTemporaryDir tmp;
    const QString script = tmp.filePath("convert.py");
    QFile::copy(":/tools/glb_to_car_mesh.py", script);
    QProcess p;
    p.start(converterPython(), { script, f, dst, "--kind", kind, "--model", name });
    if (!p.waitForStarted(10000)) {
        setStatus(pythonMissingText());
        return QString();
    }
    if (!p.waitForFinished(120000) || p.exitStatus() != QProcess::NormalExit || p.exitCode() != 0) {
        QDir(dst).removeRecursively();
        const QString err = QString::fromUtf8(p.readAllStandardError()).trimmed();
        qWarning("Studio: model not added: %s", qPrintable(err));
        setStatus(err.contains("numpy") ? numpyMissingText() : QStringLiteral("Not added: ") + err.section('\n', -1));
        return QString();
    }
    emit modelsChanged();
    setStatus(QStringLiteral("Added ") + words.value(kind) + QStringLiteral(" ") + name);
    return QStringLiteral("folder:") + folder;
#else
    return QString();
#endif
}

QString StudioBackend::addFromComputer(const QString &folder)
{
    if (!QStringList{ "faces", "needles", "rings", "patterns", "pictures" }.contains(folder))
        return QString();
#ifdef E85_HAVE_WIDGETS
    // start in the Windows user's Downloads when running in WSL, else the home folder
    QString start = QDir::homePath();
#ifdef Q_OS_WIN
    const QString dlStart = QStandardPaths::writableLocation(QStandardPaths::DownloadLocation);
    if (!dlStart.isEmpty())
        start = dlStart;
#endif
    const QDir users("/mnt/c/Users");
    for (const QFileInfo &u : users.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot))
        if (QFileInfo(u.absoluteFilePath() + "/Downloads").isDir() && !u.fileName().startsWith("All") && u.fileName() != "Public"
            && u.fileName() != "Default" && !u.fileName().startsWith("Default")) { start = u.absoluteFilePath() + "/Downloads"; break; }
    const QString f = QFileDialog::getOpenFileName(nullptr, QStringLiteral("Add a picture to ") + folder, start,
                                                   QStringLiteral("Pictures (*.svg *.png *.jpg *.jpeg)"));
    if (f.isEmpty())
        return QString();
    const QString dst = m_libRoot + "/" + folder + "/" + QFileInfo(f).fileName();
    if (QFileInfo(f).canonicalFilePath() != QFileInfo(dst).canonicalFilePath()) {
        QFile::remove(dst);
        if (!QFile::copy(f, dst)) {
            setStatus(QStringLiteral("Cannot copy ") + f + QStringLiteral(" to ") + dst);
            return QString();
        }
    }
    rescanAssets();
    setStatus(QStringLiteral("Added ") + QFileInfo(f).fileName() + QStringLiteral(" to ") + folder);
    return dst;
#else
    setStatus(QStringLiteral("No file picker here: copy the file into ") + m_libRoot + "/" + folder + QStringLiteral(", then Look again"));
    return QString();
#endif
}

void StudioBackend::clearAsset(const QString &kind, const QString &itemId)
{
    if (!hasDoc())
        return;
    if (m_syncTimer.isActive()) { m_syncTimer.stop(); syncFromCanvas(); }
    const QString folder = kind == QLatin1String("needle") ? "needles" : "dials";
    const QString pre = "art/" + folder + "/item_" + ThemePackage::slug(itemId)
                      + ((kind == QLatin1String("ring") || kind == QLatin1String("pattern")) ? "_" + kind : QString()) + ".";
    ThemeDoc next = m_doc;
    bool any = false;
    for (auto it = next.files.begin(); it != next.files.end();) {
        if (it.key().startsWith(pre)) { it = next.files.erase(it); any = true; }
        else ++it;
    }
    if (any)
        edit(next);
}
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

// S3e: the theme file carries the whole car it is made for (name, redline, gauge ranges), so the head unit's
// gauges use the same ranges as the Studio, whatever car it is
ThemeDoc StudioBackend::withCar(const ThemeDoc &d) const
{
    ThemeDoc out = d;
    ThemePackage::addModels(&out, m_libRoot + QStringLiteral("/models"));    // the 3D models its Model widgets use go with it
    QString id = out.manifest.value("vehicle").toString();
    if (id.isEmpty())
        id = VehicleProfiles::defaultId();
    QVariantMap v = m_core.vehicles().get(id);
    if (v.isEmpty())
        return out;                                      // keep whatever copy the file already has
    v.remove("custom");
    out.manifest.insert("vehicle_profile", QJsonObject::fromVariantMap(v));
    return out;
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
    for (const QString &k : std::as_const(keys)) {
        if (k == canvasKey() || k == QLatin1String("studio_preview") || k.startsWith("pkg_") || LayoutManager::builtinKeys().contains(k))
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
#ifdef Q_OS_WIN
    // every drive that is not C: (a USB stick shows as D:, E: ...), with its name when it has one
    for (const QFileInfo &fi : QDir::drives()) {
        const QString root = fi.absoluteFilePath();                      // "D:/"
        if (root.startsWith(QLatin1String("C:"), Qt::CaseInsensitive))
            continue;
        const QString vol = QStorageInfo(root).name();
        const QString label = QStringLiteral("Drive ") + root.left(2).toUpper() + (vol.isEmpty() ? QString() : QStringLiteral(" (") + vol + QStringLiteral(")"));
        m_usb << QVariantMap{ { "path", root }, { "label", label } };
    }
#endif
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
    emit canvasReloaded(true);
    setStatus(msg);
}

// ------------------------------------------------------------------ S3: Library preview
QVariantMap StudioBackend::shownProfile() const
{
    if (!m_previewPath.isEmpty()) {
        const QString id = m_previewDoc.manifest.value("designed_for").toString();
        return m_core.profiles().get(m_core.profiles().has(id) ? id : ScreenProfiles::defaultId());
    }
    return profile();
}

bool StudioBackend::previewFile(const QString &path)
{
    ThemeDoc d;
    QString err;
    if (!ThemePackage::read(path, &d, &err)) {
        setStatus(QStringLiteral("Cannot show: ") + err);
        return false;
    }
    syncFromCanvas();                               // the open theme keeps every change made so far
    LayoutManager &lm = m_core.layouts();
    m_applying = true;
    if (lm.styling())
        lm.cancelStyle();                           // nothing can be edited while another theme is only being looked at
    if (!ThemePackage::install(ThemePackage::viewFor(d, false), QStringLiteral("studio_preview"), lm.layoutsDir(),
                               m_core.config().packagesRoot(), &err, true)) {
        m_applying = false;
        setStatus(QStringLiteral("Cannot show: ") + err);
        if (hasDoc())
            showOnCanvas();
        return false;
    }
    lm.reloadAndSelect(QStringLiteral("studio_preview"));
    m_applying = false;
    m_previewDoc = d;
    m_previewPath = path;
    m_shownId = shownProfile().value("id").toString();
    emit previewChanged();
    setStatus(QStringLiteral("Showing ") + d.name() + QStringLiteral(" (press Open to work on it)"));
    return true;
}

QVariantList StudioBackend::inkBounds(const QVariant &image) const
{
    const QImage img = image.value<QImage>().convertToFormat(QImage::Format_ARGB32);
    if (img.isNull() || img.width() < 2 || img.height() < 2)
        return { 0.0, 0.0, 1.0, 1.0 };
    int x0 = img.width(), y0 = img.height(), x1 = -1, y1 = -1;
    for (int y = 0; y < img.height(); ++y) {
        const QRgb *line = reinterpret_cast<const QRgb *>(img.constScanLine(y));
        for (int x = 0; x < img.width(); ++x)
            if (qAlpha(line[x]) > 24) {
                if (x < x0) x0 = x;
                if (x > x1) x1 = x;
                if (y < y0) y0 = y;
                if (y > y1) y1 = y;
            }
    }
    if (x1 < 0)
        return { 0.0, 0.0, 1.0, 1.0 };              // nothing drawn (yet): the whole box
    const double W = img.width(), H = img.height();
    return { x0 / W, y0 / H, (x1 + 1) / W, (y1 + 1) / H };
}

void StudioBackend::endFilePreview()
{
    if (m_previewPath.isEmpty())
        return;
    m_previewPath.clear();
    m_previewDoc = ThemeDoc();
    m_shownId = shownProfile().value("id").toString();
    emit previewChanged();
    if (hasDoc())
        showOnCanvas();
}

bool StudioBackend::openFile(const QString &path)
{
    if (!m_previewPath.isEmpty()) {
        m_previewPath.clear();
        m_previewDoc = ThemeDoc();
        m_shownId.clear();
        emit previewChanged();
    }
    ThemeDoc d;
    QString err;
    if (!ThemePackage::read(path, &d, &err)) {
        setStatus(QStringLiteral("Cannot open: ") + err);
        return false;
    }
    const QStringList p = ThemePackage::problems(d, true);      // a theme still being built may have no items yet
    if (!p.isEmpty()) {
        setStatus(QStringLiteral("Cannot open: ") + p.first());
        return false;
    }
    // S3e: a theme made for a car this PC does not have brings that car with it
    const bool kept = m_core.vehicles().adopt(d.manifest.value("vehicle_profile").toObject().toVariantMap());
    openDoc(d, path, d, QStringLiteral("Opened ") + d.name()
                        + (kept ? QStringLiteral(" (its car was added to File > Car)") : QString()));
    return true;
}

ThemePackage::LegacySources StudioBackend::sources(E85Core &core)
{
    ThemeManager *tm = &core.theme();
    ThemePackage::LegacySources src;
    src.themesDir = core.config().themesDir();
    src.packagesRoot = core.config().packagesRoot();
    src.presetBlock = [tm](const QString &k) { return tm->presetTheme(k); };
    src.shapes = [](const QJsonObject &o) { return LayoutManager::shapesFromJson(o); };
    return src;
}

ThemeDoc StudioBackend::convertLegacy(E85Core &core, const QJsonObject &layoutFile, const QString &key,
                                      const QString &profileId, const QString &author)
{
    QVariantMap prof = core.profiles().get(profileId);
    if (prof.isEmpty())
        prof = core.profiles().get(ScreenProfiles::defaultId());
    ThemeDoc d = ThemePackage::fromLegacy(layoutFile, key, sources(core), prof, VehicleProfiles::defaultId(), author);
    // S2: the Z4 road settings used to be one car-wide setting; an old theme keeps the look it had
    const Config &cfg = core.config();
    for (const QJsonValue &v : d.layout.value("items").toArray()) {
        const QJsonObject it = v.toObject();
        if (it.value("type").toString() != QLatin1String("zcar"))
            continue;
        const QString id = it.value("id").toString();
        QJsonObject w = d.widgets.value(id);
        QJsonObject cl = w.value("cluster").toObject();
        const QList<QPair<QString, bool>> fx{ { "zc_speed_lines", cfg.zcarSpeed() }, { "zc_lamp_posts", cfg.zcarPosts() },
                                              { "zc_trees", cfg.zcarTrees() }, { "zc_kerbs", cfg.zcarKerbs() },
                                              { "zc_scan", cfg.zcarScan() } };
        for (const auto &f : fx)
            if (!cl.contains(f.first))
                cl.insert(f.first, f.second);
        w.insert("cluster", cl);
        d.widgets.insert(id, w);
    }
    return d;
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

QString StudioBackend::saveBlocker() const
{
    // S3g: only Cluster mode is strict. In Head unit mode the checks are advice: the theme saves and
    // exports however the user likes, and what the checks found stays listed in Test Drive > Checks.
    if (!hasDoc() || themeMode() != QLatin1String("cluster"))
        return QString();
    QStringList blocks;
    for (const QVariant &v : ThemePackage::standardsIssues(m_doc)) {
        const QVariantMap m = v.toMap();
        if (m.value("level") == QLatin1String("block"))
            blocks << m.value("text").toString();
    }
    if (blocks.isEmpty())
        return QString();
    QString s = blocks.first();
    if (themeMode() == QLatin1String("cluster") && s.startsWith(QStringLiteral("Cluster mode needs")))
        s += QStringLiteral(" (or switch the theme to Head unit mode)");
    if (blocks.size() > 1)
        s += QStringLiteral(" (and %1 more: see Test Drive > Checks)").arg(blocks.size() - 1);
    return s;
}

bool StudioBackend::save(const QString &previewFile)
{
    if (!hasDoc())
        return false;
    syncFromCanvas();                               // S2: the very last editor change is saved too
    const QString blocker = saveBlocker();          // S3: standards checks that stop a save
    if (!blocker.isEmpty()) {
        setStatus(QStringLiteral("Not saved: ") + blocker);
        return false;
    }
    if (m_path.isEmpty())
        return saveAs(docName(), previewFile);
    if (!previewFile.isEmpty()) {
        QFile f(previewFile);
        if (f.open(QIODevice::ReadOnly))
            m_doc.files.insert("preview_" + profileId() + ".png", f.readAll());
    }
    m_doc.manifest.insert("modified", QDateTime::currentDateTime().toString(Qt::ISODate));
    QString err;
    if (!ThemePackage::write(m_path, withCar(m_doc), &err)) {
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
    syncFromCanvas();
    if (!saveBlocker().isEmpty())
        return save(previewFile);                   // reports what stops it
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
    syncFromCanvas();
    // S3: the standards checks come first, so a theme that may not go to the car says why
    const QString blocker = saveBlocker();
    if (!blocker.isEmpty()) {
        setStatus(QStringLiteral("Export refused: ") + blocker);
        return status();
    }
    const bool strict = themeMode() == QLatin1String("cluster");
    QString why;
    if (strict && m_checks && !m_checks->passedFor(m_doc, &why)) {
        setStatus(QStringLiteral("Export refused: ") + why + QStringLiteral(" (Cluster mode must pass every check: see Test Drive > Checks)"));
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
    QString werr;
    if (!ThemePackage::write(out, withCar(m_doc), &werr)) {      // S3e: written fresh, so it carries the car as it is now
        setStatus(QStringLiteral("Export failed: cannot write ") + dir + (werr.isEmpty() ? QString() : QStringLiteral(" (") + werr + QStringLiteral(")")));
        return status();
    }
    QString note;
    if (!strict && m_checks && m_checks->hasRun() && m_checks->blocks() > 0)
        note = QStringLiteral(" (the checks flagged %1 thing%2: see Test Drive > Checks)")
                   .arg(m_checks->blocks()).arg(m_checks->blocks() == 1 ? QString() : QStringLiteral("s"));
    setStatus(QStringLiteral("Exported ") + docName() + QStringLiteral(" to ") + dir + note);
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
    if (ThemePackage::write(m_path, withCar(m_doc), &err))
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
    if (ThemePackage::write(autosaveFile(), withCar(d), &err)) {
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

void StudioBackend::record(const ThemeDoc &next)
{
    if (!hasDoc() || next == m_doc)
        return;
    m_undo.append(m_doc);
    while (m_undo.size() > kMaxUndo)
        m_undo.removeFirst();
    m_redo.clear();
    m_doc = next;
    emit docChanged();
}

void StudioBackend::syncFromCanvas()
{
    if (!hasDoc() || m_applying)
        return;
    LayoutManager &lm = m_core.layouts();
    if (lm.activeKey() != canvasKey())
        return;
    const QJsonObject now = lm.liveJson();
    if (now == m_lastCanvas)
        return;
    m_lastCanvas = now;
    const ThemeDoc next = ThemePackage::mergeLegacy(m_doc, now, sources(m_core), profile(), m_nightView);
    if (next == m_doc)
        return;
    record(next);
    setStatus(m_nightView ? QStringLiteral("Changed (night colours)") : QStringLiteral("Changed"));
}

void StudioBackend::undo()
{
    syncFromCanvas();                               // an editor change still waiting becomes its own step first
    if (m_undo.isEmpty())
        return;
    m_redo.append(m_doc);
    m_doc = m_undo.takeLast();
    showOnCanvas();
    emit docChanged();
    emit canvasReloaded(false);
    setStatus(QStringLiteral("Undone"));
}

void StudioBackend::redo()
{
    syncFromCanvas();
    if (m_redo.isEmpty())
        return;
    m_undo.append(m_doc);
    m_doc = m_redo.takeLast();
    showOnCanvas();
    emit docChanged();
    emit canvasReloaded(false);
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

void StudioBackend::setThemeMode(const QString &mode)
{
    const QString m = mode == QLatin1String("cluster") ? QStringLiteral("cluster") : QStringLiteral("head_unit");
    if (!hasDoc() || m == themeMode())
        return;
    ThemeDoc next = m_doc;
    next.manifest.insert("theme_mode", m);
    edit(next);
    if (m == QLatin1String("cluster")) {
        const QStringList miss = clusterMissing();
        setStatus(miss.isEmpty() ? QStringLiteral("Cluster mode: speed, fuel and warning lamps are all on the theme")
                                 : QStringLiteral("Cluster mode: add ") + miss.join(", ") + QStringLiteral(" before saving"));
    } else {
        setStatus(QStringLiteral("Head unit mode: speed, fuel and warning lamps are optional"));
    }
}

void StudioBackend::setNightView(bool on)
{
    if (on == m_nightView)
        return;
    syncFromCanvas();                               // keep anything still waiting in the editor
    m_nightView = on;
    showOnCanvas();
    emit docChanged();
    setStatus(on ? QStringLiteral("Night view: colour changes now go to the night palette")
                 : QStringLiteral("Day view: colour changes go to the day palette"));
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
    m_syncTimer.stop();
    QString err;
    LayoutManager &lm = m_core.layouts();
    m_applying = true;
    if (!ThemePackage::install(ThemePackage::viewFor(m_doc, m_nightView), canvasKey(), lm.layoutsDir(),
                               m_core.config().packagesRoot(), &err, true)) {
        m_applying = false;
        setStatus(QStringLiteral("Canvas cannot show this theme: ") + err);
        return;
    }
    lm.reloadAndSelect(canvasKey());
    if (!lm.styling())
        lm.beginStyle(false);                       // S2: the shared editor works on the canvas theme
    m_lastCanvas = lm.liveJson();
    m_applying = false;
}

// ------------------------------------------------------------------ S2 library

void StudioBackend::newTheme(double diagonalIn, int widthPx, int heightPx, const QString &colourSet, const QString &vehicleId)
{
    if (diagonalIn < 3 || diagonalIn > 60 || widthPx < 320 || heightPx < 200) {
        setStatus(QStringLiteral("New theme: choose a screen size and a resolution"));
        return;
    }
    // a screen profile with this size and resolution, or a new one
    ScreenProfiles &sp = m_core.profiles();
    QString pid;
    for (const QVariant &v : sp.list()) {
        const QVariantMap m = v.toMap();
        if (qAbs(m.value("diagonal_in").toDouble() - diagonalIn) < 0.05 && m.value("width_px").toInt() == widthPx
            && m.value("height_px").toInt() == heightPx) {
            pid = m.value("id").toString();
            break;
        }
    }
    if (pid.isEmpty()) {
        const QString nm = QStringLiteral("%1in %2 x %3").arg(diagonalIn).arg(widthPx).arg(heightPx);
        pid = sp.addCustom(nm, diagonalIn, widthPx, heightPx, 0, 0, 0);
        if (pid.isEmpty()) {
            setStatus(QStringLiteral("New theme: ") + sp.lastError());
            return;
        }
    }
    const QJsonObject day = m_core.theme().presetTheme(colourSet.isEmpty() ? QStringLiteral("ember") : colourSet);
    const QString car = m_core.vehicles().has(vehicleId) ? vehicleId : VehicleProfiles::defaultId();
    const ThemeDoc d = ThemePackage::newBlank(QStringLiteral("Untitled theme"), sp.get(pid), car, day);
    openDoc(d, QString(), ThemeDoc(), QStringLiteral("New theme on ") + sp.get(pid).value("name").toString()
                                          + QStringLiteral(" - add parts, then Save (you name it then)"));
}

bool StudioBackend::duplicateFile(const QString &path)
{
    ThemeDoc d;
    QString err;
    if (!ThemePackage::read(path, &d, &err)) {
        setStatus(QStringLiteral("Cannot copy: ") + err);
        return false;
    }
    const QString n = d.name() + QStringLiteral(" copy");
    const QString out = uniquePath(n, QString());
    d.manifest.insert("name", n);
    d.manifest.insert("id", QFileInfo(out).completeBaseName());
    d.manifest.insert("created", QDateTime::currentDateTime().toString(Qt::ISODate));
    d.manifest.insert("modified", QDateTime::currentDateTime().toString(Qt::ISODate));
    if (!ThemePackage::write(out, d, &err)) {
        setStatus(QStringLiteral("Cannot copy: ") + err);
        return false;
    }
    refresh();
    setStatus(QStringLiteral("Copied as ") + n);
    return true;
}

bool StudioBackend::renameFile(const QString &path, const QString &name)
{
    const QString n = name.trimmed();
    if (n.isEmpty())
        return false;
    ThemeDoc d;
    QString err;
    if (!ThemePackage::read(path, &d, &err)) {
        setStatus(QStringLiteral("Cannot rename: ") + err);
        return false;
    }
    d.manifest.insert("name", n);
    if (!ThemePackage::write(path, d, &err)) {
        setStatus(QStringLiteral("Cannot rename: ") + err);
        return false;
    }
    if (hasDoc() && QFileInfo(path).absoluteFilePath() == QFileInfo(m_path).absoluteFilePath()) {
        m_doc.manifest.insert("name", n);           // the open copy and its saved state get the new name too
        m_saved.manifest.insert("name", n);
        emit docChanged();
    }
    refresh();
    setStatus(QStringLiteral("Renamed to ") + n);
    return true;
}

bool StudioBackend::deleteFile(const QString &path)
{
    if (!QFile::remove(path)) {
        setStatus(QStringLiteral("Cannot delete ") + path);
        return false;
    }
    if (hasDoc() && QFileInfo(path).absoluteFilePath() == QFileInfo(m_path).absoluteFilePath()) {
        m_path.clear();                             // the open theme stays open, unsaved
        m_saved = ThemeDoc();
        emit docChanged();
    }
    refresh();
    setStatus(QStringLiteral("Deleted from the Library"));
    return true;
}

// ------------------------------------------------------------------ S2 test

int StudioBackend::canvasRoundTrip(E85Core &core, const QString &file)
{
    QTextStream out(stdout);
    ThemeDoc d;
    QString err;
    if (!ThemePackage::read(file, &d, &err)) {
        out << "FAIL " << file << ": " << err << Qt::endl;
        return 1;
    }
    QVariantMap prof = core.profiles().get(d.manifest.value("designed_for").toString());
    if (prof.isEmpty())
        prof = core.profiles().get(ScreenProfiles::defaultId());
    LayoutManager &lm = core.layouts();
    const QString key = QStringLiteral("studio_canvas");
    auto pass = [&](const ThemeDoc &in, bool night, ThemeDoc *outDoc) {
        if (!ThemePackage::install(ThemePackage::viewFor(in, night), key, lm.layoutsDir(), core.config().packagesRoot(), &err, true))
            return false;
        lm.reloadAndSelect(key);
        if (lm.activeKey() != key) {
            err = QStringLiteral("the canvas theme did not load");
            return false;
        }
        *outDoc = ThemePackage::mergeLegacy(in, lm.liveJson(), sources(core), prof, night);
        return true;
    };
    ThemeDoc a, b, n1, n2;
    if (!pass(d, false, &a) || !pass(a, false, &b) || !pass(b, true, &n1) || !pass(n1, true, &n2)) {
        out << "FAIL " << file << ": " << err << Qt::endl;
        return 1;
    }
    QStringList bad;
    auto ids = [](const ThemeDoc &x) {
        QStringList l;
        for (const QJsonValue &v : x.layout.value("items").toArray()) {
            const QJsonObject it = v.toObject();
            l << it.value("id").toString() + "/" + it.value("type").toString() + "/" + QString::number(it.value("x").toDouble(), 'f', 3)
                     + "," + QString::number(it.value("y").toDouble(), 'f', 3) + "," + QString::number(it.value("w").toDouble(), 'f', 3)
                     + "," + QString::number(it.value("h").toDouble(), 'f', 3);
        }
        return l;
    };
    if (!(a == b))
        bad << QStringLiteral("a second read-back changed the theme (edits would drift)");
    if (!(n1 == n2) || !(n1 == b))
        bad << QStringLiteral("night view changed the theme without an edit");
    if (ids(a) != ids(d))
        bad << QStringLiteral("items or positions changed");
    if (a.palettes.value("day").toObject().value("colours") != d.palettes.value("day").toObject().value("colours"))
        bad << QStringLiteral("day colours changed");
    if (a.palettes.value("night").toObject().value("colours") != d.palettes.value("night").toObject().value("colours"))
        bad << QStringLiteral("night colours changed");
    for (const QString &id : d.widgets.keys())
        if (a.widgets.value(id).value("cluster") != d.widgets.value(id).value("cluster"))
            bad << QString("look of " + id + " changed");
    if (a.manifest != d.manifest)
        bad << QStringLiteral("manifest changed");
    for (const QString &f : d.files.keys())
        if (a.files.value(f) != d.files.value(f))
            bad << QString("file " + f + " changed");
    if (!bad.isEmpty()) {
        out << "FAIL " << d.name() << ": " << bad.join("; ") << Qt::endl;
        return 1;
    }
    out << "OK   " << d.name() << " (" << ids(d).size() << " items, day and night read back unchanged)" << Qt::endl;
    return 0;
}


// ---- S3e: custom card shapes (Shape tab > shape points > Save as custom shape) ----
// S3g: custom shapes are files in the shapes folder (one .json each: { name, pts, smooth }), so shapes made
// elsewhere can be dropped in. The old custom-shapes.json is moved into the folder once.
void StudioBackend::loadCustomShapes()
{
    const QString dir = m_libRoot + QStringLiteral("/shapes");
    QFile old(m_studioDir + QStringLiteral("/custom-shapes.json"));
    if (old.open(QIODevice::ReadOnly)) {
        const QJsonDocument d = QJsonDocument::fromJson(old.readAll());
        old.close();
        for (const QJsonValue &v : d.array()) {
            const QJsonObject o = v.toObject();
            const QString fn = dir + "/" + ThemePackage::slug(o.value("name").toString()) + ".json";
            QSaveFile f(fn);
            if (!QFileInfo::exists(fn) && f.open(QIODevice::WriteOnly)) { f.write(QJsonDocument(o).toJson()); f.commit(); }
        }
        old.rename(m_studioDir + QStringLiteral("/custom-shapes.moved.json"));
    }
    m_customShapes.clear();
    for (const QFileInfo &fi : QDir(dir).entryInfoList(QStringList() << "*.json", QDir::Files, QDir::Name)) {
        QFile f(fi.absoluteFilePath());
        if (!f.open(QIODevice::ReadOnly))
            continue;
        QVariantMap m = QJsonDocument::fromJson(f.readAll()).object().toVariantMap();
        if (m.value("pts").toList().size() < 6)
            continue;                                    // not a shape file
        if (m.value("name").toString().isEmpty())
            m.insert("name", fi.completeBaseName());
        m.insert("file", fi.absoluteFilePath());
        m_customShapes << m;
    }
    emit customShapesChanged();
}

void StudioBackend::writeCustomShapes()
{
    for (const QVariant &v : std::as_const(m_customShapes)) {
        QVariantMap m = v.toMap();
        QString fn = m.value("file").toString();
        if (fn.isEmpty())
            fn = m_libRoot + "/shapes/" + ThemePackage::slug(m.value("name").toString()) + ".json";
        if (QFileInfo::exists(fn))
            continue;
        m.remove("file");
        QSaveFile f(fn);
        if (f.open(QIODevice::WriteOnly)) { f.write(QJsonDocument(QJsonObject::fromVariantMap(m)).toJson()); f.commit(); }
    }
}

QString StudioBackend::saveCustomShape(const QVariantList &pts, bool smooth)
{
    if (pts.size() < 6)
        return QString();
    int n = 1;                                            // the next free number
    for (const QVariant &v : std::as_const(m_customShapes)) {
        const QString nm = v.toMap().value(QStringLiteral("name")).toString();
        if (nm.startsWith(QStringLiteral("Custom shape ")))
            n = qMax(n, nm.mid(13).toInt() + 1);
    }
    QVariantMap m;
    m.insert(QStringLiteral("name"), QStringLiteral("Custom shape %1").arg(n));
    m.insert(QStringLiteral("pts"), pts);
    m.insert(QStringLiteral("smooth"), smooth);
    m_customShapes.append(m);
    writeCustomShapes();
    loadCustomShapes();                                   // S3g: read back, so each shape knows its file
    return m.value(QStringLiteral("name")).toString();
}

void StudioBackend::deleteCustomShape(int index)
{
    if (index < 0 || index >= m_customShapes.size())
        return;
    const QString fn = m_customShapes.at(index).toMap().value("file").toString();
    if (!fn.isEmpty())
        QFile::remove(fn);
    m_customShapes.removeAt(index);
    writeCustomShapes();
    emit customShapesChanged();
}

// ---- S3v: the pipette ----
void StudioBackend::startPipette(QObject *anyItem)
{
    auto *item = qobject_cast<QQuickItem *>(anyItem);
    QQuickWindow *w = item ? item->window() : nullptr;
    if (!w)
        return;
    m_pipetteImg = w->grabWindow();                  // the window as it is now, before the pipette's cover shows
    m_pipetteK = w->width() > 0 ? double(m_pipetteImg.width()) / w->width() : 1;   // screen scaling (125 % ...)
    m_pipetteOn = !m_pipetteImg.isNull();
    emit pipetteChanged();
}

QString StudioBackend::colourAt(double x, double y) const
{
    if (m_pipetteImg.isNull())
        return QString();
    const int px = qBound(0, int(x * m_pipetteK), m_pipetteImg.width() - 1);
    const int py = qBound(0, int(y * m_pipetteK), m_pipetteImg.height() - 1);
    return QColor(m_pipetteImg.pixel(px, py)).name(QColor::HexRgb).toUpper();
}

void StudioBackend::endPipette(const QString &colour)
{
    m_pipetteOn = false;
    m_pipetteImg = QImage();
    emit pipetteChanged();
    emit pipetted(colour);
}
