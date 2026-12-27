#include <QGuiApplication>
#include <QCoreApplication>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QTemporaryDir>
#include "studiobackend.h"
#include "codewidget.h"
#include "screenfit.h"

#include "config.h"
#include "fdc2core.h"
#include "layoutmanager.h"
#include "screenprofiles.h"
#include "studiochecks.h"
#include "thememanager.h"

#include <QBuffer>
#include <QDateTime>
#include <QDesktopServices>
#include <QDirIterator>
#include <QImageReader>
#include <QMap>
#include <QImage>
#include <QCursor>
#include <QQuickItem>
#include <QMouseEvent>
#include <QQuickWindow>
#include <QColor>
#include <QCryptographicHash>
#include <QDir>
#include <QSettings>
#include <QFontDatabase>
#include <QHash>
#include <QSet>
#include <algorithm>
#include <functional>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QPair>
#include <QSaveFile>
#include <QTextStream>
#ifdef FDC2_HAVE_WIDGETS
#include <QFileDialog>
#endif
#include <QJsonObject>
#include <QUrl>
#include <QtGlobal>

namespace {
const int kMaxUndo = 50;
const QString kThemeExt = QStringLiteral(".fdc2theme");
const QString kThemeFilter = QStringLiteral("FDC2 theme (*.fdc2theme *.e85theme)");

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
const QStringList kPartFolders{ "themes", "colour palettes", "faces", "needles", "rings", "patterns", "pictures", "shapes", "gauges", "materials", "scenes", "cogs", "lettering", "icons", "widgets" };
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

StudioBackend::StudioBackend(FDC2Core &core, const QString &studioDataDir, const QString &headUnitDataDir, QObject *parent)
    : QObject(parent), m_core(core), m_studioDir(studioDataDir), m_huDir(headUnitDataDir)
{
    // S3g: the themes and parts folder (chosen in File, remembered); themes are read from there, none are built in
    QDir().mkpath(m_studioDir);
    m_libRoot = libraryRootFor(m_studioDir);
    QDir().mkpath(m_libRoot);
    ensureLibraryFolders();
    // .e85theme files get the project's name: the same file, called .fdc2theme
    for (const QFileInfo &fi : QDir(libraryDir()).entryInfoList({ QStringLiteral("*.e85theme") }, QDir::Files)) {
        const QString to = fi.absolutePath() + "/" + fi.completeBaseName() + kThemeExt;
        if (!QFileInfo::exists(to) && QFile::rename(fi.absoluteFilePath(), to))
            qInfo("Studio: %s is now %s", qPrintable(fi.fileName()), qPrintable(QFileInfo(to).fileName()));
    }
    {   // themes saved in the Studio's old private Library come along once
        QJsonObject st = readSettings(m_studioDir);
        if (!st.value("old_library_moved").toBool()) {
            for (const QFileInfo &fi : QDir(m_studioDir + "/library").entryInfoList(ThemePackage::fileFilters(), QDir::Files))
                if (!QFileInfo::exists(libraryDir() + "/" + fi.fileName()))
                    QFile::copy(fi.absoluteFilePath(), libraryDir() + "/" + fi.fileName());
            st["old_library_moved"] = true;
            writeSettings(m_studioDir, st);
        }
    }
    // S3g: the one theme that comes with the build: put back in the themes folder whenever it is missing
    {
        const QString std = libraryDir() + QStringLiteral("/standard.fdc2theme");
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
    m_core.config().setReverseCamera(true);         // Test Drive in reverse shows the parking sensors and the camera view, as its tip says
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
    if (qApp)
        qApp->installEventFilter(this);
    m_syncTimer.setSingleShot(true);
    m_syncTimer.setInterval(350);
    connect(&m_syncTimer, &QTimer::timeout, this, [this] {
        // a slow or paused drag, or a held - / + or arrow key, stays one undo step: wait until it is let go
        if (m_held || QGuiApplication::mouseButtons() != Qt::NoButton)
            m_syncTimer.start();
        else
            syncFromCanvas();
    });
    LayoutManager *lm = &m_core.layouts();
    connect(lm, &LayoutManager::changed, this, [this] { if (!m_applying) m_syncTimer.start(); });
    connect(lm, &LayoutManager::themeDataChanged, this, [this] { if (!m_applying) m_syncTimer.start(); });
    {   // themes saved between 20 and 24 December 2026 left without their 3D models (they were looked for in the old folder):
        // put in once, so they show on a phone or head unit without being saved again
        QJsonObject st = readSettings(m_studioDir);
        if (!st.value("models_put_in").toBool()) {
            for (const QFileInfo &fi : QDir(libraryDir()).entryInfoList(ThemePackage::fileFilters(), QDir::Files)) {
                ThemeDoc d;
                QString err;
                if (!ThemePackage::read(fi.absoluteFilePath(), &d, &err))
                    continue;
                const int before = d.files.size();
                ThemePackage::addModels(&d, FDC2Core::modelsDir(m_libRoot));
                if (d.files.size() > before && ThemePackage::write(fi.absoluteFilePath(), d, &err))
                    qInfo("Studio: put the 3D models into %s", qPrintable(fi.fileName()));
            }
            st["models_put_in"] = true;
            writeSettings(m_studioDir, st);
        }
    }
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
        const QString out = libraryDir() + "/" + ThemePackage::slug(key) + ".fdc2theme";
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

// Where the folder is when none was chosen: FDC2_LIBRARY, else "Documents/FDC2 Studio" (Windows), "Downloads/FDC2"
// on the Windows side of WSL, else "FDC2" in the home folder.
QString StudioBackend::defaultLibraryRoot()
{
    const QString env = qEnvironmentVariable("FDC2_LIBRARY");
    if (!env.isEmpty())
        return env;
#ifdef Q_OS_WIN
    // The Windows app: Documents\FDC2 Studio, with a folder for every kind of part. The first time, whatever is in
    // Downloads\FDC2 (where the Studio kept it before there was an app) is copied across; the old folder is left alone.
    QString docs = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation);
    if (docs.isEmpty())
        docs = QDir::homePath();
    // the folder chosen while installing, else Documents\FDC2 Studio (the installer is a 32-bit program, so it is in that part of the registry)
    const QString chosen = QSettings(QStringLiteral("HKEY_LOCAL_MACHINE\\SOFTWARE\\FDC2Studio"), QSettings::Registry32Format).value("LibraryDir").toString();
    const QString root = chosen.isEmpty() ? docs + "/FDC2 Studio" : QDir::fromNativeSeparators(chosen);
    const QString old = QStandardPaths::writableLocation(QStandardPaths::DownloadLocation) + "/FDC2";
    if (!QFileInfo::exists(root) && QFileInfo(old + "/themes").isDir()) {
        QDirIterator it(old, QDir::Files | QDir::Hidden, QDirIterator::Subdirectories);
        while (it.hasNext()) {
            const QString f = it.next(), rel = QDir(old).relativeFilePath(f);
            QDir().mkpath(QFileInfo(root + "/" + rel).absolutePath());
            QFile::copy(f, root + "/" + rel);
        }
    }
    return root;
#endif
    // Ubuntu on Windows: the same folder as the Windows app when there is one, else Downloads/FDC2
    for (const QFileInfo &u : QDir("/mnt/c/Users").entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name))
        for (const QString &p : { u.absoluteFilePath() + "/Documents/FDC2 Studio", u.absoluteFilePath() + "/Downloads/FDC2" })
            if (QFileInfo(p + "/themes").isDir())
                return p;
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
    FDC2Core::seedSceneFolders(m_libRoot);          // the road, kerbs, lamp post, tree and the solid Z4, given once
    // starter parts, each given once (one you delete stays deleted); your own files go in beside them
    for (const QString &k : { QStringLiteral("needles"), QStringLiteral("faces"), QStringLiteral("rings"), QStringLiteral("patterns"), QStringLiteral("pictures"),
                              QStringLiteral("materials"), QStringLiteral("scenes/hills"), QStringLiteral("cogs"), QStringLiteral("icons/chunky") }) {
        const bool inside = k.contains('/');       // one starter that is a folder: given whole, once
        if (inside && QFileInfo::exists(m_libRoot + "/" + k.section('/', 0, 0) + "/.defaults_given"))
            continue;
        if (inside)
            QDir().mkpath(m_libRoot + "/" + k);
        QFile mark(m_libRoot + "/" + (inside ? k.section('/', 0, 0) : k) + "/.defaults_given");
        QStringList given;
        if (mark.open(QIODevice::ReadOnly)) {
            given = QString::fromUtf8(mark.readAll()).split('\n', Qt::SkipEmptyParts);
            mark.close();
        }
        const int had = int(given.size());
        const QDir res(":/starters/" + k);
        for (const QString &f : res.entryList(QDir::Files, QDir::Name)) {
            if (given.contains(f))
                continue;
            given << f;
            const QString to = m_libRoot + "/" + k + "/" + f;
            if (!QFileInfo::exists(to) && QFile::copy(res.filePath(f), to))
                QFile::setPermissions(to, QFile::ReadOwner | QFile::WriteOwner | QFile::ReadGroup | QFile::ReadOther);
        }
        if (given.size() > had && mark.open(QIODevice::WriteOnly | QIODevice::Truncate))
            mark.write(given.join('\n').toUtf8() + '\n');
    }
    // the ten artwork pictures given for a short while in December 2026: taken out again if they were never changed (a theme
    // that uses one carries its own copy)
    {
        static const QHash<QString, QByteArray> old{ { "alloy", "8aab1fa94fa5dbce2cf84b1f2a2d1187" }, { "carbon", "3299d44b5c21bf2c3bc92833e600a154" },
            { "enamel", "7120ef17be9e221ce3a487f4f43aa097" }, { "hud", "fca48cb4be76b57595aa442e0fc5cc7a" }, { "lcd", "995ea8fabfb56c41ed86d0dc7894ca16" },
            { "leather", "546bbb152ff5e2d72dd3c606c529d166" }, { "neon_grid", "6571ae95c50c296163b533ce80d41ef9" }, { "space", "8cefcf89b70d997413ec7ac21cc1a2f5" },
            { "steel", "124f57adbe02de221ff79fcb1c18563e" }, { "walnut", "347d6cc09196c84353272fd6abbb1690" } };
        const QString dir = m_libRoot + "/pictures/";
        for (auto it = old.begin(); it != old.end(); ++it) {
            QFile f(dir + "fdc2_" + it.key() + ".jpg");
            if (f.open(QIODevice::ReadOnly)) {
                const bool same = QCryptographicHash::hash(f.readAll(), QCryptographicHash::Md5).toHex() == it.value();
                f.close();
                if (same) f.remove();
            }
        }
        QFile c(dir + "CREDITS.txt");
        if (c.open(QIODevice::ReadOnly)) {
            const bool same = QCryptographicHash::hash(c.readAll(), QCryptographicHash::Md5).toHex() == "4cde4c66ec6122f29c4d48dcb553b4af";
            c.close();
            if (same) c.remove();
        }
    }
    QDir().mkpath(FDC2Core::codeDir(m_libRoot));
    writeGuide("widget_my", FDC2Core::codeDir(m_libRoot) + "/README.txt");
    if (!QFileInfo::exists(FDC2Core::codeDir(m_libRoot) + "/.from_themes"))        // the watch movement came with a theme, it is no part of its own
        CodeWidgets::setBrought(FDC2Core::codeDir(m_libRoot), { QStringLiteral("movement") }, true);
    {   // the example code widget, given once
        const QString ex = FDC2Core::codeDir(m_libRoot) + "/speed ring", mark = FDC2Core::codeDir(m_libRoot) + "/.defaults_given";
        if (!QFileInfo::exists(mark)) {
            QDir().mkpath(ex);
            for (const QString &f : QDir(":/starters/widgets/speed ring").entryList(QDir::Files))
                if (QFile::copy(":/starters/widgets/speed ring/" + f, ex + "/" + f))
                    QFile::setPermissions(ex + "/" + f, QFile::ReadOwner | QFile::WriteOwner | QFile::ReadGroup | QFile::ReadOther);
            QFile m(mark);
            if (m.open(QIODevice::WriteOnly)) m.write("speed ring\n");
            m_allowExample = true;
            QTimer::singleShot(0, this, [this] { scanWidgets(); emit filesChanged(); });      // once the app is up
        }
    }
    for (const QString &k : kWidgetFolders)          // S3v: widgets/models, gsensor, visualiser: each with its README
        writeGuide("widget_" + k, FDC2Core::widgetsDir(m_libRoot) + "/" + k + "/README.txt");
    for (const QString &k : kSceneFolders)          // widgets/models/model, ground, edging, prop: each with its own README
        writeGuide("scene_" + k, FDC2Core::modelsDir(m_libRoot) + "/" + k + "/README.txt");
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
        if (k == QLatin1String("themes") || k == QLatin1String("shapes") || k == QLatin1String("colour palettes") || k == QLatin1String("gauges") || k == QLatin1String("widgets"))
            continue;
        if (k == QLatin1String("materials") || k == QLatin1String("scenes") || k == QLatin1String("lettering") || k == QLatin1String("icons")) {
            m_assets.insert(k, scanMade(k));
            continue;
        }
        QVariantList l;
        for (const QFileInfo &fi : QDir(m_libRoot + "/" + k).entryInfoList(QDir::Files, QDir::Name))
            if (exts.contains(fi.suffix().toLower()))
                l << QVariantMap{ { "name", fi.completeBaseName() }, { "file", fi.absoluteFilePath() },
                                  { "url", QString::fromUtf8(QUrl::fromLocalFile(fi.absoluteFilePath()).toEncoded()) } };
        m_assets.insert(k, l);
    }
    scanWidgets();
    emit filesChanged();
    readTextures();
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

// ---- materials, scenes, lettering and icon sets people make (each folder's README has the rules)
static QString fileUrl(const QString &f) { return QString::fromUtf8(QUrl::fromLocalFile(f).toEncoded()); }
static const QStringList kPicExts{ "svg", "png", "jpg", "jpeg" };

QVariantList StudioBackend::scanMade(const QString &kind) const
{
    QVariantList l;
    const QDir dir(m_libRoot + "/" + kind);
    auto json = [](const QString &f) { QFile x(f); return x.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(x.readAll()).object() : QJsonObject(); };
    if (kind == QLatin1String("materials")) {
        QStringList taken;
        for (const QFileInfo &fi : dir.entryInfoList({ "*.json" }, QDir::Files, QDir::Name | QDir::IgnoreCase)) {
            const QJsonObject o = json(fi.absoluteFilePath());
            if (o.isEmpty()) { l << QVariantMap{ { "name", fi.completeBaseName() }, { "file", fi.absoluteFilePath() }, { "problem", QStringLiteral("cannot be read: check its commas and quotes") } }; continue; }
            QVariantMap m{ { "name", o.value("name").toString(fi.completeBaseName()).left(40) }, { "file", fi.absoluteFilePath() }, { "data", o.toVariantMap() } };
            const QString pic = QFileInfo(o.value("picture").toString()).fileName();
            if (!pic.isEmpty()) {
                taken << pic;
                if (dir.exists(pic)) { m["pic"] = dir.absoluteFilePath(pic); m["url"] = fileUrl(dir.absoluteFilePath(pic)); }
                else m["problem"] = QStringLiteral("its picture is missing: ") + pic;
            }
            l << m;
        }
        for (const QFileInfo &fi : dir.entryInfoList(QDir::Files, QDir::Name | QDir::IgnoreCase))        // a picture on its own is a material too
            if (kPicExts.contains(fi.suffix().toLower()) && !taken.contains(fi.fileName()))
                l << QVariantMap{ { "name", fi.completeBaseName() }, { "file", fi.absoluteFilePath() }, { "pic", fi.absoluteFilePath() }, { "url", fileUrl(fi.absoluteFilePath()) }, { "data", QVariantMap() } };
        // a texture as it was downloaded: the zip itself, or a folder of its pictures. Made ready once, in the background (readTextures)
        QFileInfoList sets = dir.entryInfoList({ "*.zip" }, QDir::Files, QDir::Name | QDir::IgnoreCase);
        sets += dir.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name | QDir::IgnoreCase);
        for (const QFileInfo &fi : sets) {
            const QString ready = textureDir(fi), pic = ready + "/" + textureSlug(fi) + ".jpg";
            QVariantMap m{ { "name", textureName(fi) }, { "file", fi.absoluteFilePath() }, { "set", true }, { "data", QVariantMap{ { "shine", 1.6 }, { "pattern_size", 1.6 } } } };
            QFile why(ready + "/problem.txt");
            if (QFileInfo::exists(pic)) { m["pic"] = pic; m["url"] = fileUrl(pic); m["maps"] = json(ready + "/maps.json").toVariantMap(); }
            else if (why.open(QIODevice::ReadOnly)) m["problem"] = QString::fromUtf8(why.readAll());
            else { m["problem"] = QStringLiteral("getting it ready\u2026"); m["busy"] = true; }
            l << m;
        }
    } else if (kind == QLatin1String("scenes")) {
        for (const QFileInfo &fi : dir.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name | QDir::IgnoreCase)) {
            const QJsonObject o = json(fi.absoluteFilePath() + "/scene.json");
            if (o.isEmpty())
                continue;
            QVariantMap s{ { "colour", o.value("colour").toString("#05070B") } };
            QVariantList layers;
            QString problem;
            for (const QJsonValue &v : o.value("layers").toArray()) {
                QVariantMap y = v.toObject().toVariantMap();
                const QString pic = fi.absoluteFilePath() + "/" + QFileInfo(y.value("picture").toString()).fileName();
                if (!QFileInfo(pic).isFile() || !kPicExts.contains(QFileInfo(pic).suffix().toLower())) { problem = QStringLiteral("a picture is missing: ") + y.value("picture").toString(); continue; }
                y.remove("picture"); y["file"] = pic; y["url"] = fileUrl(pic);
                if (layers.size() < 12) layers << y;
            }
            s["layers"] = layers;
            l << QVariantMap{ { "name", o.value("name").toString(fi.fileName()).left(40) }, { "file", fi.absoluteFilePath() }, { "scene", s }, { "problem", problem } };
        }
    } else if (kind == QLatin1String("lettering")) {
        static QHash<QString, QString> fam;                   // each file loaded once, so its picture can be shown
        for (const QFileInfo &fi : dir.entryInfoList({ "*.ttf", "*.otf" }, QDir::Files, QDir::Name | QDir::IgnoreCase)) {
            const QString k = fi.absoluteFilePath() + "|" + QString::number(fi.lastModified().toSecsSinceEpoch());
            if (!fam.contains(k)) fam.insert(k, QFontDatabase::applicationFontFamilies(QFontDatabase::addApplicationFont(fi.absoluteFilePath())).value(0));
            l << QVariantMap{ { "name", fi.completeBaseName() }, { "file", fi.absoluteFilePath() }, { "family", fam.value(k) },
                              { "problem", fam.value(k).isEmpty() ? QStringLiteral("not a typeface that can be used") : fi.size() > 6 * 1024 * 1024 ? QStringLiteral("too big: up to 6 MB") : QString() } };
        }
    } else if (kind == QLatin1String("icons")) {
        for (const QFileInfo &fi : dir.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name | QDir::IgnoreCase)) {
            QVariantMap urls;
            for (const QFileInfo &p : QDir(fi.absoluteFilePath()).entryInfoList(QDir::Files, QDir::Name))
                if (kPicExts.contains(p.suffix().toLower()))
                    urls.insert(p.completeBaseName().toLower(), fileUrl(p.absoluteFilePath()));
            if (!urls.isEmpty())
                l << QVariantMap{ { "name", fi.fileName() }, { "file", fi.absoluteFilePath() }, { "urls", urls } };
        }
    }
    return l;
}

// Puts one of them into the open theme (its files are copied in, so the theme works anywhere) and says what to set:
// ---- texture zips: Poly Haven and the like, used as they were downloaded. tools/textures/texture_set.py takes the pictures out;
// here they become three small ones a card's shader reads: <name>.jpg the colour (with its dark corners baked in), <name>__n.jpg the
// bumps (red, green) and roughness (blue), <name>__h.jpg metal (red) and height (green). They sit beside the autosave, not in the folder.
QString StudioBackend::textureSlug(const QFileInfo &fi) { return "mat_" + ThemePackage::slug(textureName(fi)); }
QString StudioBackend::textureName(const QFileInfo &fi)
{
    QString n = fi.isDir() ? fi.fileName() : fi.completeBaseName();
    static const QRegularExpression tail(QStringLiteral("(?i)([ _.-]+(blend|gltf|mtlx|jpg|jpeg|png|exr|zip|usd|all|\\d+k)|[ _-]*\\(\\d+\\))$"));
    for (QString was; was != n;) { was = n; n.remove(tail); }
    n.replace('_', ' ');
    return n.isEmpty() ? fi.fileName() : n.left(1).toUpper() + n.mid(1, 39);
}
QString StudioBackend::textureDir(const QFileInfo &fi) const
{
    const qint64 size = fi.isDir() ? 0 : fi.size();
    return m_studioDir + "/autosave/textures/" + textureSlug(fi) + "_" + QString::number(fi.lastModified().toSecsSinceEpoch()) + "_" + QString::number(size);
}

static QImage mapOf(const QString &dir, const QString &file, QImage::Format f, int side, QString *bad)
{
    if (file.isEmpty()) return {};
    QImageReader r(dir + "/" + file);
    r.setAllocationLimit(1024);
    const QSize full = r.size();
    if (full.isValid() && qMax(full.width(), full.height()) > side) r.setScaledSize(full.scaled(side, side, Qt::KeepAspectRatio));
    const QImage i = r.read();
    if (i.isNull()) { if (bad) *bad = QFileInfo(file).suffix().toUpper() + QStringLiteral(" pictures cannot be read here: download it with JPG or PNG ticked"); return {}; }
    return i.convertToFormat(f);
}

bool StudioBackend::packTexture(const QString &from, const QString &to, const QString &slug, const QJsonObject &m, QString *why)
{
    QString bad;
    QImage col = mapOf(from, m.value("colour").toString(), QImage::Format_RGB32, 1024, &bad);
    if (col.isNull() && !bad.isEmpty()) { *why = bad; return false; }
    if (col.isNull()) { col = QImage(64, 64, QImage::Format_RGB32); col.fill(QColor(150, 150, 150)); }
    const QSize s = col.size().scaled(512, 512, Qt::KeepAspectRatio);
    auto grey = [&](const char *k) { return mapOf(from, m.value(QLatin1String(k)).toString(), QImage::Format_RGB32, 1024, nullptr); };
    auto fit = [&](const QImage &i, const QSize &z) { return i.isNull() ? i : i.scaled(z, Qt::IgnoreAspectRatio, Qt::SmoothTransformation); };
    const QImage arm = grey("arm");                                    // three in one: red dark corners, green roughness, blue metal
    const QImage ao = fit(m.contains("ao") ? grey("ao") : arm, col.size());
    if (!ao.isNull())
        for (int y = 0; y < col.height(); ++y) {
            QRgb *c = reinterpret_cast<QRgb *>(col.scanLine(y)); const QRgb *a = reinterpret_cast<const QRgb *>(ao.constScanLine(y));
            for (int x = 0; x < col.width(); ++x) { const int k = 64 + qRed(a[x]) * 3 / 4; c[x] = qRgb(qRed(c[x]) * k / 255, qGreen(c[x]) * k / 255, qBlue(c[x]) * k / 255); }
        }
    const bool gloss = !m.contains("rough") && m.contains("gloss");
    const QImage nor = fit(grey("normal"), s), rgh = fit(m.contains("rough") ? grey("rough") : gloss ? grey("gloss") : arm, s), met = fit(m.contains("metal") ? grey("metal") : arm, s), hgt = fit(grey("height"), s);
    const bool ownMetal = m.contains("metal"), ownRough = m.contains("rough") || gloss, dx = m.value("dx").toBool();
    QImage n(s, QImage::Format_RGB32), h(s, QImage::Format_RGB32);
    auto up = [&](int x, int y) { return qRed(reinterpret_cast<const QRgb *>(hgt.constScanLine((y + s.height()) % s.height()))[(x + s.width()) % s.width()]); };
    double metal = 0;
    for (int y = 0; y < s.height(); ++y) {
        QRgb *np = reinterpret_cast<QRgb *>(n.scanLine(y)), *hp = reinterpret_cast<QRgb *>(h.scanLine(y));
        for (int x = 0; x < s.width(); ++x) {
            int nx = 128, ny = 128;
            if (!nor.isNull()) { const QRgb q = reinterpret_cast<const QRgb *>(nor.constScanLine(y))[x]; nx = qRed(q); ny = dx ? 255 - qGreen(q) : qGreen(q); }
            else if (!hgt.isNull()) { nx = qBound(0, 128 + (up(x - 1, y) - up(x + 1, y)) * 2, 255); ny = qBound(0, 128 + (up(x, y + 1) - up(x, y - 1)) * 2, 255); }      // no bumps picture: worked out from the heights
            int r = 150; if (!rgh.isNull()) { const QRgb q = reinterpret_cast<const QRgb *>(rgh.constScanLine(y))[x]; r = ownRough ? qRed(q) : qGreen(q); if (gloss) r = 255 - r; }
            int t = 0; if (!met.isNull()) { const QRgb q = reinterpret_cast<const QRgb *>(met.constScanLine(y))[x]; t = ownMetal ? qRed(q) : qBlue(q); }
            metal += t; np[x] = qRgb(nx, ny, r); hp[x] = qRgb(t, hgt.isNull() ? 128 : up(x, y), 0);
        }
    }
    QDir().mkpath(to);
    if (!n.save(to + "/" + slug + "__n.jpg", "JPG", 93) || !h.save(to + "/" + slug + "__h.jpg", "JPG", 90) || !col.save(to + "/" + slug + ".jpg", "JPG", 90)) { *why = QStringLiteral("cannot write to ") + to; return false; }
    QFile f(to + "/maps.json");
    if (f.open(QIODevice::WriteOnly))
        f.write(QJsonDocument(QJsonObject{ { "bumps", !nor.isNull() || !hgt.isNull() }, { "rough", !rgh.isNull() }, { "metal", metal > 255.0 * s.width() * s.height() * 0.02 }, { "height", !hgt.isNull() }, { "ao", !ao.isNull() } }).toJson());
    return true;
}

// one at a time, in the background: the Studio never waits for it
void StudioBackend::readTextures()
{
    if (m_texBusy) return;
    for (const QVariant &v : m_assets.value("materials").toList()) {
        const QVariantMap a = v.toMap();
        if (!a.value("busy").toBool()) continue;
        const QFileInfo fi(a.value("file").toString());
        const QString ready = textureDir(fi), slug = textureSlug(fi);
        QDir().mkpath(ready);
        m_texBusy = true;
        const QString work = ready + "/work", script = ready + "/read.py";
        QFile::remove(script); QFile::copy(":/tools/texture_set.py", script);
        auto *p = new QProcess(this);
        auto done = [this, p, ready, slug, work, script](const QString &err) {
            QString why = err;
            const QByteArray said = p->readAllStandardOutput().trimmed();
            if (why.isEmpty()) packTexture(work, ready, slug, QJsonDocument::fromJson(said).object(), &why);
            QDir(work).removeRecursively(); QFile::remove(script);
            if (!why.isEmpty()) { QFile f(ready + "/problem.txt"); if (f.open(QIODevice::WriteOnly)) f.write(why.toUtf8()); }
            p->deleteLater(); m_texBusy = false; rescanAssets();
        };
        connect(p, &QProcess::errorOccurred, this, [done](QProcess::ProcessError e) { if (e == QProcess::FailedToStart) done(
#ifdef Q_OS_WIN
            QStringLiteral("the converter is missing: run the FDC2 Studio installer again and tick \"3D model upload\""));
#else
            QStringLiteral("python3 is needed to read it (sudo apt install python3 python3-numpy)"));
#endif
        });
        connect(p, qOverload<int, QProcess::ExitStatus>(&QProcess::finished), this, [p, done](int code, QProcess::ExitStatus st) {
            const QString e = QString::fromUtf8(p->readAllStandardError()).trimmed().section('\n', -1);
            if (st == QProcess::NormalExit && code == 0) { done(QString()); return; }
            done(e.contains("NOEXR") || e.contains("numpy") ? QStringLiteral("its EXR pictures cannot be read here. Download it again with JPG ticked, or (Ubuntu) pip install OpenEXR --break-system-packages")
                 : e.isEmpty() ? QStringLiteral("it could not be read") : e);
        });
        p->start(converterPython(), { script, fi.absoluteFilePath(), work });
        return;
    }
}

bool StudioBackend::mouseIn(QQuickItem *i) const { return i && i->window() && i->contains(i->mapFromGlobal(QCursor::pos())); }

QString StudioBackend::python() { return converterPython(); }

// materials { pic }, scenes { scene }, lettering { font }, icons { set }, cogs { pic }. {} when it did not work.
QVariantMap StudioBackend::useMade(const QString &kind, const QString &file)
{
    if (!hasDoc())
        return {};
    if (m_syncTimer.isActive()) { m_syncTimer.stop(); syncFromCanvas(); }
    ThemeDoc next = m_doc;
    QString why;
    auto put = [&](const QString &folder, const QString &base, const QString &from) {
        QFile in(from);
        if (!in.open(QIODevice::ReadOnly) || in.size() > 8 * 1024 * 1024) { why = QFileInfo(from).fileName() + QStringLiteral(" cannot be read, or is over 8 MB"); return QString(); }
        for (auto it = next.files.begin(); it != next.files.end();)
            it = it.key().startsWith("art/" + folder + "/" + base + ".") ? next.files.erase(it) : std::next(it);
        next.files.insert("art/" + folder + "/" + base + "." + QFileInfo(from).suffix().toLower(), in.readAll());
        return base;
    };
    const QString nm = ThemePackage::slug(QFileInfo(file).completeBaseName());
    QVariantMap out, rec;
    for (const QVariant &v : m_assets.value(kind).toList())
        if (v.toMap().value("file").toString() == file) rec = v.toMap();
    if (rec.isEmpty() || !rec.value("problem").toString().isEmpty()) {
        setStatus(rec.isEmpty() ? QStringLiteral("It is not in your folder any more. File > Themes and parts folder > Look again.") : rec.value("name").toString() + ": " + rec.value("problem").toString());
        return {};
    }
    if (kind == QLatin1String("materials")) {
        out["name"] = rec.value("name");
        const QString pic = rec.value("pic").toString();
        if (rec.value("set").toBool()) {                               // a texture set: its bumps, roughness and metal go in with it
            const QString b = QFileInfo(pic).completeBaseName(), d = QFileInfo(pic).absolutePath() + "/" + b;
            out["pic"] = put("pictures", b, pic); put("pictures", b + "__n", d + "__n.jpg"); put("pictures", b + "__h", d + "__h.jpg");
        } else if (!pic.isEmpty()) out["pic"] = put("pictures", "mat_" + ThemePackage::slug(QFileInfo(pic).completeBaseName()), pic);
    } else if (kind == QLatin1String("cogs")) {
        out["pic"] = put("pictures", "cog_" + nm, file);
    } else if (kind == QLatin1String("lettering")) {
        out["font"] = "own_" + put("fonts", nm, file);
    } else if (kind == QLatin1String("icons")) {
        const QString set = ThemePackage::slug(QFileInfo(file).fileName());
        const QVariantMap u = rec.value("urls").toMap();
        for (auto it = u.cbegin(); it != u.cend() && why.isEmpty(); ++it)
            put("pictures", "icon_" + set + "_" + it.key(), QUrl(it.value().toString()).toLocalFile());
        out["set"] = "own_" + set;
    } else if (kind == QLatin1String("scenes")) {
        QVariantMap s = rec.value("scene").toMap();
        QVariantList layers;
        for (const QVariant &v : s.value("layers").toList()) {
            QVariantMap y = v.toMap();
            y["pic"] = put("pictures", "scene_" + ThemePackage::slug(QFileInfo(file).fileName()) + "_" + ThemePackage::slug(QFileInfo(y.value("file").toString()).completeBaseName()), y.value("file").toString());
            y.remove("file"); y.remove("url");
            layers << y;
        }
        s["layers"] = layers; s["name"] = rec.value("name");
        out["scene"] = s;
    }
    if (!why.isEmpty()) { setStatus(why); return {}; }
    if (next.files != m_doc.files)
        edit(next);
    setStatus(QStringLiteral("Used ") + rec.value("name").toString());
    return out;
}

QString StudioBackend::slugOf(const QString &s) const { return ThemePackage::slug(s); }

// a card's material as it is set now, kept in the materials folder under a name
bool StudioBackend::saveMaterial(const QString &name, const QVariantMap &data)
{
    const QString key = ThemePackage::slug(name);
    if (key.isEmpty()) { setStatus(QStringLiteral("Give the material a name first")); return false; }
    QString to = m_libRoot + "/materials/" + key + ".json";
    for (int n = 2; QFileInfo::exists(to); ++n) to = m_libRoot + "/materials/" + key + "_" + QString::number(n) + ".json";
    QJsonObject o = QJsonObject::fromVariantMap(data);
    o["name"] = name.trimmed();
    const QString pic = data.value("picture").toString();                 // one made from a picture: the picture goes with it
    if (!pic.isEmpty()) {
        QString got;
        for (auto it = m_doc.files.cbegin(); it != m_doc.files.cend(); ++it)
            if (it.key().startsWith("art/pictures/" + pic + ".")) {
                got = QFileInfo(it.key()).fileName();
                if (!QFileInfo::exists(m_libRoot + "/materials/" + got)) { QFile p(m_libRoot + "/materials/" + got); if (p.open(QIODevice::WriteOnly)) p.write(it.value()); }
            }
        if (got.isEmpty()) { setStatus(QStringLiteral("Its picture is not in this theme")); return false; }
        o["picture"] = got;
    }
    QFile f(to);
    if (!f.open(QIODevice::WriteOnly) || f.write(QJsonDocument(o).toJson()) < 0) { setStatus(QStringLiteral("Cannot save it in ") + m_libRoot + "/materials"); return false; }
    f.close();
    rescanAssets();
    setStatus(QStringLiteral("Saved ") + name.trimmed() + QStringLiteral(": it is under your own materials"));
    return true;
}

QString StudioBackend::useAsset(const QString &kind, const QString &file, const QString &itemId)
{
    if (!hasDoc())
        return QString();
    if (m_syncTimer.isActive()) { m_syncTimer.stop(); syncFromCanvas(); }   // keep edits not read back from the canvas yet
    QString f = file;
    if (f.startsWith("file://"))
        f = QUrl(f).toLocalFile();
    else if (f.startsWith("qrc:/"))
        f = f.mid(3);                               // a picture that comes with the Studio (an artwork's)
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
#ifdef FDC2_HAVE_WIDGETS
    return true;
#else
    return false;
#endif
}

// ---- the PC's own file window (Windows Explorer's on Windows) ----
void StudioBackend::openFolder(const QString &name) const
{
    QDesktopServices::openUrl(QUrl::fromLocalFile(m_libRoot + "/" + name));
}

QString StudioBackend::browseFolder(const QString &title, const QString &from) const
{
#ifdef FDC2_HAVE_WIDGETS
    return QFileDialog::getExistingDirectory(nullptr, title, from.isEmpty() ? QStandardPaths::writableLocation(QStandardPaths::DownloadLocation) : from);
#else
    Q_UNUSED(title) Q_UNUSED(from)
    return QString();
#endif
}

// Save a copy anywhere on this PC, under any name. The theme that is open stays the one in the Library.
bool StudioBackend::saveCopyTo()
{
#ifdef FDC2_HAVE_WIDGETS
    if (!hasDoc())
        return false;
    syncFromCanvas();
    const QString start = QStandardPaths::writableLocation(QStandardPaths::DownloadLocation) + "/" + ThemePackage::slug(docName()) + kThemeExt;
    QString f = QFileDialog::getSaveFileName(nullptr, QStringLiteral("Save a copy of this theme"), start, kThemeFilter);
    if (f.isEmpty())
        return false;
    if (!f.endsWith(kThemeExt, Qt::CaseInsensitive))
        f += kThemeExt;
    QString err;
    if (!ThemePackage::write(f, withCar(m_doc), &err)) {
        setStatus(QStringLiteral("Not saved: ") + err);
        return false;
    }
    setStatus(QStringLiteral("Saved a copy: ") + QDir::toNativeSeparators(f));
    return true;
#else
    return false;
#endif
}

// A theme file from anywhere on this PC joins the Library. Returns its path there, or "" when nothing was added.
QString StudioBackend::browseTheme()
{
#ifdef FDC2_HAVE_WIDGETS
    const QString f = QFileDialog::getOpenFileName(nullptr, QStringLiteral("Add a theme to the Library"),
        QStandardPaths::writableLocation(QStandardPaths::DownloadLocation), kThemeFilter);
    if (f.isEmpty())
        return QString();
    if (QFileInfo(f).absolutePath() == QFileInfo(libraryDir()).absoluteFilePath())
        return f;                                                       // it is already in the Library
    ThemeDoc d;
    QString err;
    if (!ThemePackage::read(f, &d, &err)) {
        setStatus(QStringLiteral("Cannot add it: ") + err);
        return QString();
    }
    const QString to = uniquePath(d.name(), QString());
    if (!QFile::copy(f, to)) {
        setStatus(QStringLiteral("Cannot copy it into the Library"));
        return QString();
    }
    ThemePackage::installModels(d, FDC2Core::modelsDir(m_libRoot));     // its 3D models join yours, so they can be used and edited
    ThemePackage::installCode(d, FDC2Core::codeDir(m_libRoot), false, true);  // so do its code widgets (each asks before it runs)
    if (CodeWidgets::instance()) CodeWidgets::instance()->rescan();
    emit modelsChanged();
    refresh();
    setStatus(QStringLiteral("Added ") + d.name() + QStringLiteral(" to the Library"));
    return to;
#else
    return QString();
#endif
}

QString StudioBackend::addCarModel()
{
    return addSceneModel(QStringLiteral("model"));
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
#ifdef FDC2_HAVE_WIDGETS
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

// ---------------------------------------------------------------- widgets people make
const QString kWidgetExt = QStringLiteral(".fdc2widget");

void StudioBackend::scanWidgets()
{
    m_savedWidgets.clear();
    const QString dir = FDC2Core::codeDir(m_libRoot), pics = m_studioDir + "/autosave/widgets";
    QDir().mkpath(pics);
    QFileInfoList files = QDir(dir).entryInfoList({ "*" + kWidgetExt }, QDir::Files, QDir::Name | QDir::IgnoreCase);
    const QString gdir = m_libRoot + "/gauges";                    // gauges saved one at a time live in a folder of their own
    files += QDir(gdir).entryInfoList({ "*" + kWidgetExt }, QDir::Files, QDir::Name | QDir::IgnoreCase);
    for (const QFileInfo &fi : files) {
        ThemeDoc d;
        QString err;
        if (!ThemePackage::read(fi.absoluteFilePath(), &d, &err) || d.manifest.value("kind").toString() != QLatin1String("widget"))
            continue;
        QString url;
        const QByteArray png = d.files.value("preview.png");
        if (!png.isEmpty()) {                       // its picture, unpacked beside the autosave for the Parts page
            const QString p = pics + "/" + fi.completeBaseName() + "_" + QString::number(fi.lastModified().toSecsSinceEpoch()) + ".png";
            QFile f(p);
            if (!f.exists() && f.open(QIODevice::WriteOnly)) { f.write(png); f.close(); }
            url = QUrl::fromLocalFile(p).toString();
        }
        m_savedWidgets << QVariantMap{ { "gauge", fi.absolutePath() == QFileInfo(gdir).absoluteFilePath() }, { "name", d.name() }, { "file", fi.absoluteFilePath() }, { "url", url },
                                       { "aspect", d.manifest.value("aspect").toDouble(1.6) }, { "count", int(d.layout.value("items").toArray().size()) } };
    }
    if (CodeWidgets *c = CodeWidgets::instance()) {
        c->rescan();
        if (m_allowExample) { m_allowExample = false; c->allow(QStringLiteral("speed ring")); }      // it came with the Studio itself
    }
}

static double aspectOf(const ThemeDoc &d, const QVariantMap &profile)       // the theme's screen, width / height
{
    const double w = profile.value("width_px").toDouble(), h = profile.value("height_px").toDouble();
    if (w > 0 && h > 0) return w / h;
    const QJsonArray mm = d.layout.value("canvas_mm").toArray();
    return mm.size() == 2 && mm.at(1).toDouble() > 0 ? mm.at(0).toDouble() / mm.at(1).toDouble() : 16.0 / 9.0;
}

bool StudioBackend::saveWidget(const QString &name, const QStringList &ids, const QString &canvasPng, const QVariantList &stage)
{
    const QString key = ThemePackage::slug(name);
    if (!hasDoc() || ids.isEmpty() || key.isEmpty()) {
        setStatus(QStringLiteral("Give the widget a name first"));
        return false;
    }
    if (m_syncTimer.isActive()) m_syncTimer.stop();
    syncFromCanvas();
    ThemeDoc w;
    double x0 = 1, y0 = 1, x1 = 0, y1 = 0;
    QList<QJsonObject> its;
    for (const QJsonValue &v : m_doc.layout.value("items").toArray()) {
        const QJsonObject o = v.toObject();
        if (!ids.contains(o.value("id").toString()))
            continue;
        its << o;
        x0 = qMin(x0, o.value("x").toDouble()); y0 = qMin(y0, o.value("y").toDouble());
        x1 = qMax(x1, o.value("x").toDouble() + o.value("w").toDouble()); y1 = qMax(y1, o.value("y").toDouble() + o.value("h").toDouble());
    }
    if (its.isEmpty() || x1 <= x0 || y1 <= y0)
        return false;
    const double bw = x1 - x0, bh = y1 - y0, A = aspectOf(m_doc, profile());
    QJsonArray items;
    QByteArray looks;
    for (QJsonObject o : its) {
        const QString id = o.value("id").toString();
        o["x"] = (o.value("x").toDouble() - x0) / bw; o["y"] = (o.value("y").toDouble() - y0) / bh;
        o["w"] = o.value("w").toDouble() / bw; o["h"] = o.value("h").toDouble() / bh;
        for (const char *k : { "size_mm", "min_mm", "max_mm", "zone" }) o.remove(QLatin1String(k));
        items << o;
        w.widgets.insert(id, m_doc.widgets.value(id));
        looks += QJsonDocument(m_doc.widgets.value(id)).toJson(QJsonDocument::Compact);
        const QString own = "item_" + ThemePackage::slug(id);                    // its own face, needle, ring and pattern
        for (auto it = m_doc.files.cbegin(); it != m_doc.files.cend(); ++it) {
            const QString base = it.key().section('/', -1).section('.', 0, 0);
            if ((it.key().startsWith("art/dials/") || it.key().startsWith("art/needles/")) && (base == own || base == own + "_ring" || base == own + "_pattern"))
                w.files.insert(it.key(), it.value());
        }
    }
    for (auto it = m_doc.files.cbegin(); it != m_doc.files.cend(); ++it)         // the pictures its items name
        if (it.key().startsWith("art/pictures/") && looks.contains("\"" + QFileInfo(it.key()).completeBaseName().remove(QRegularExpression("__[nh]$")).toUtf8() + "\""))
            w.files.insert(it.key(), it.value());
        else if (it.key().startsWith("art/fonts/") && looks.contains("\"own_" + QFileInfo(it.key()).completeBaseName().toUtf8() + "\""))
            w.files.insert(it.key(), it.value());                                  // its own lettering
        else if (it.key().startsWith("art/pictures/icon_")) {                    // its own icon set
            const QByteArray n = QFileInfo(it.key()).completeBaseName().toUtf8().mid(5);
            for (int c = int(n.indexOf('_')); c > 0; c = int(n.indexOf('_', c + 1)))
                if (looks.contains("\"own_" + n.left(c) + "\"")) { w.files.insert(it.key(), it.value()); break; }
        }
    w.layout = QJsonObject{ { "items", items } };
    w.palettes = m_doc.palettes;
    w.manifest = QJsonObject{ { "format_version", 2 }, { "kind", "widget" }, { "id", key }, { "name", name.trimmed() }, { "author", m_doc.manifest.value("author") },
                              { "created", QDateTime::currentDateTime().toString(Qt::ISODate) }, { "aspect", bw * A / bh }, { "share", QJsonArray{ bw, bh } } };
    ThemePackage::addModels(&w, FDC2Core::modelsDir(m_libRoot));
    ThemePackage::addCode(&w, FDC2Core::codeDir(m_libRoot));
    QImage pic(canvasPng);
    if (!pic.isNull()) {
        const QRectF st = stage.size() == 4 ? QRectF(stage[0].toDouble() * pic.width(), stage[1].toDouble() * pic.height(), stage[2].toDouble() * pic.width(), stage[3].toDouble() * pic.height()) : QRectF(pic.rect());
        const QRect r = QRectF(st.x() + x0 * st.width(), st.y() + y0 * st.height(), bw * st.width(), bh * st.height()).toAlignedRect().intersected(pic.rect());
        QBuffer b;
        b.open(QIODevice::WriteOnly);
        pic.copy(r).scaled(480, 480, Qt::KeepAspectRatio, Qt::SmoothTransformation).save(&b, "PNG");
        w.files.insert("preview.png", b.data());
        QFile::remove(canvasPng);
    }
    // one gauge on its own goes to the gauges folder, anything else to the widgets
    static const QStringList notGauges{ "shape", "picture", "line", "label", "lamps", "controls", "zcar", "gforce", "visual", "volume", "music", "carplay", "custom", "scene", "cog",
                                        "clock", "obc", "laptimer", "gear", "dtc", "camera", "roof" };
    const bool gauge = its.size() == 1 && !notGauges.contains(its.first().value("type").toString());
    const QString dir = gauge ? m_libRoot + "/gauges" : FDC2Core::codeDir(m_libRoot);
    QDir().mkpath(dir);
    QString to = dir + "/" + key + kWidgetExt;
    for (int n = 2; QFileInfo::exists(to); ++n)
        to = dir + "/" + key + "_" + QString::number(n) + kWidgetExt;
    QString err;
    if (!ThemePackage::write(to, w, &err)) {
        setStatus(QStringLiteral("Cannot save the widget: ") + err);
        return false;
    }
    scanWidgets();
    emit filesChanged();
    setStatus(QStringLiteral("Saved ") + name.trimmed() + (gauge ? QStringLiteral(": it is in Parts > Your gauges") : QStringLiteral(": it is in Parts > Widgets")));
    return true;
}

QStringList StudioBackend::insertWidget(const QString &file, double cx, double cy)
{
    ThemeDoc w;
    QString err;
    if (!hasDoc() || !ThemePackage::read(file, &w, &err) || w.manifest.value("kind").toString() != QLatin1String("widget")) {
        setStatus(QStringLiteral("Cannot add this widget: ") + (err.isEmpty() ? QStringLiteral("it is not a widget file") : err));
        return {};
    }
    if (m_syncTimer.isActive()) m_syncTimer.stop();
    syncFromCanvas();
    ThemePackage::installModels(w, FDC2Core::modelsDir(m_libRoot));
    if (ThemePackage::installCode(w, FDC2Core::codeDir(m_libRoot), false) && CodeWidgets::instance())
        CodeWidgets::instance()->rescan();
    ThemeDoc next = m_doc;
    const double A = aspectOf(m_doc, profile()), wa = qMax(0.05, w.manifest.value("aspect").toDouble(1.6));
    // as tall as it was on its own screen, in its own proportions, and never bigger than this one
    double h = qBound(0.06, w.manifest.value("share").toArray().at(1).toDouble(0.3), 1.0), bw = h * wa / A;
    if (bw > 1.0) { h /= bw; bw = 1.0; }
    const double x0 = qBound(0.0, (cx < 0 ? 0.5 : cx) - bw / 2, 1.0 - bw), y0 = qBound(0.0, (cy < 0 ? 0.5 : cy) - h / 2, 1.0 - h);
    QJsonArray items = next.layout.value("items").toArray();
    QSet<QString> have;
    int top = 0;
    bool window = false;
    for (const QJsonValue &v : items) { have << v.toObject().value("id").toString(); top = qMax(top, v.toObject().value("z").toInt()); window |= v.toObject().value("type").toString() == QLatin1String("carplay"); }
    QHash<QString, QString> picName;                       // a picture's name here, when that name was taken by another
    for (auto it = w.files.cbegin(); it != w.files.cend(); ++it) {
        if (!it.key().startsWith("art/pictures/"))
            continue;
        const QString base = QFileInfo(it.key()).completeBaseName(), ext = QFileInfo(it.key()).suffix();
        QString b = base;
        auto taken = [&](const QString &n) { for (auto f = next.files.cbegin(); f != next.files.cend(); ++f) if (f.key().startsWith("art/pictures/" + n + ".")) return f.value() != it.value(); return false; };
        for (int n = 2; taken(b); ++n) b = base + "_" + QString::number(n);
        picName.insert(base, b);
        next.files.insert("art/pictures/" + b + "." + ext, it.value());
    }
    std::function<QJsonValue(const QJsonValue &)> swap = [&](const QJsonValue &v) -> QJsonValue {
        if (v.isString()) return picName.contains(v.toString()) ? QJsonValue(picName.value(v.toString())) : v;
        if (v.isObject()) { QJsonObject o = v.toObject(); for (auto it = o.begin(); it != o.end(); ++it) it.value() = swap(it.value()); return o; }
        return v;
    };
    QStringList out;
    QJsonArray src = w.layout.value("items").toArray();
    QList<QJsonObject> order;
    for (const QJsonValue &v : src) order << v.toObject();
    std::stable_sort(order.begin(), order.end(), [](const QJsonObject &a, const QJsonObject &b) { return a.value("z").toInt() < b.value("z").toInt(); });
    for (QJsonObject o : order) {
        const QString type = o.value("type").toString(), was = o.value("id").toString();
        if (type == QLatin1String("carplay") && window)
            continue;                                      // one app window on a screen: yours stays
        QString id;
        for (int n = 1; id.isEmpty() || have.contains(id); ++n) id = type + "_" + QString::number(n);
        have << id;
        o["id"] = id; o["region"] = "free"; o["z"] = ++top;
        o["x"] = x0 + o.value("x").toDouble() * bw; o["y"] = y0 + o.value("y").toDouble() * h;
        o["w"] = o.value("w").toDouble() * bw; o["h"] = o.value("h").toDouble() * h;
        items << o;
        next.widgets.insert(id, picName.isEmpty() ? w.widgets.value(was) : swap(w.widgets.value(was)).toObject());
        const QString a = "item_" + ThemePackage::slug(was), b = "item_" + ThemePackage::slug(id);
        for (auto it = w.files.cbegin(); it != w.files.cend(); ++it) {
            const QString base = it.key().section('/', -1).section('.', 0, 0);
            if (base == a || base == a + "_ring" || base == a + "_pattern")
                next.files.insert(it.key().section('/', 0, 1) + "/" + b + base.mid(a.size()) + "." + QFileInfo(it.key()).suffix(), it.value());
        }
        out << id;
    }
    next.layout["items"] = items;
    ThemePackage::updateSizes(&next, profile());
    edit(next);
    emit modelsChanged();
    setStatus(QStringLiteral("Added ") + w.name());
    return out;
}

bool StudioBackend::deleteWidget(const QString &file)
{
    const QString dir = QDir(FDC2Core::codeDir(m_libRoot)).canonicalPath(), gdir = QDir(m_libRoot + "/gauges").canonicalPath();
    const QFileInfo fi(file);
    if (dir.isEmpty() || (fi.canonicalPath() != dir && (fi.canonicalPath() != gdir || fi.isDir())) || !(fi.isDir() || fi.fileName().endsWith(kWidgetExt)))
        return false;                                      // only something in the widgets or gauges folder
    const bool ok = fi.isDir() ? QDir(fi.absoluteFilePath()).removeRecursively() : QFile::remove(fi.absoluteFilePath());
    scanWidgets();
    emit filesChanged();
    setStatus(ok ? QStringLiteral("Deleted from your widgets. Themes that use it keep their own copy.") : QStringLiteral("Cannot delete it"));
    return ok;
}

QString StudioBackend::addWidgetFile()
{
#ifdef FDC2_HAVE_WIDGETS
    const QString f = QFileDialog::getOpenFileName(nullptr, QStringLiteral("Add a widget"), QStandardPaths::writableLocation(QStandardPaths::DownloadLocation),
                                                   QStringLiteral("FDC2 widget (*.fdc2widget Widget.qml)"));
    if (f.isEmpty())
        return QString();
    const QString dir = FDC2Core::codeDir(m_libRoot);
    if (QFileInfo(f).fileName() == QLatin1String("Widget.qml")) {        // a code widget: its folder comes across
        const QDir from = QFileInfo(f).dir();
        const QString to = dir + "/" + from.dirName(), why = CodeWidgets::goodId(from.dirName()) ? CodeWidgets::check(from.absolutePath()) : QStringLiteral("use letters, numbers, spaces, - and _ in its folder's name");
        if (!why.isEmpty()) { setStatus(QStringLiteral("Not added: ") + why); return QString(); }
        if (QFileInfo::exists(to)) { setStatus(QStringLiteral("There is already a widget folder called ") + from.dirName()); return QString(); }
        QDir().mkpath(to);
        for (const QFileInfo &x : from.entryInfoList(QDir::Files)) QFile::copy(x.absoluteFilePath(), to + "/" + x.fileName());
        CodeWidgets::setBrought(dir, { from.dirName() }, false);          // added by you: it belongs in Parts
        scanWidgets(); emit filesChanged(); setStatus(QStringLiteral("Added ") + from.dirName());
        return to;
    }
    ThemeDoc d;
    QString err;
    if (!ThemePackage::read(f, &d, &err) || d.manifest.value("kind").toString() != QLatin1String("widget")) {
        setStatus(QStringLiteral("Not added: it is not a widget file"));
        return QString();
    }
    QString to = dir + "/" + QFileInfo(f).fileName();
    for (int n = 2; QFileInfo::exists(to); ++n)
        to = dir + "/" + QFileInfo(f).completeBaseName() + "_" + QString::number(n) + kWidgetExt;
    QFile::copy(f, to);
    scanWidgets(); emit filesChanged(); setStatus(QStringLiteral("Added ") + d.name());
    return to;
#else
    return QString();
#endif
}

QString StudioBackend::addFromComputer(const QString &folder)
{
    if (!QStringList{ "faces", "needles", "rings", "patterns", "pictures", "materials", "cogs", "lettering" }.contains(folder))
        return QString();
#ifdef FDC2_HAVE_WIDGETS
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
    const QString f = QFileDialog::getOpenFileName(nullptr, QStringLiteral("Add to ") + folder, start,
                                                   folder == QLatin1String("lettering") ? QStringLiteral("Typefaces (*.ttf *.otf)") : folder == QLatin1String("materials") ? QStringLiteral("Pictures, texture zips and materials (*.zip *.png *.jpg *.jpeg *.svg *.json)")
                                                   : QStringLiteral("Pictures (*.svg *.png *.jpg *.jpeg)"));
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
QString StudioBackend::autosaveFile() const { return m_studioDir + "/autosave/current.fdc2theme"; }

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
    ThemePackage::addModels(&out, FDC2Core::modelsDir(m_libRoot));    // the 3D models its Model widgets use go with it
    ThemePackage::addCode(&out, FDC2Core::codeDir(m_libRoot));        // and the code widgets
    {   // the screen it is made for, so any other PC or device can show it at its own size
        const QVariantMap p = m_core.profiles().get(out.manifest.value("designed_for").toString());
        if (!p.isEmpty())
            out.manifest.insert("screen", QJsonObject{ { "name", p.value("name").toString() }, { "diagonal_in", p.value("diagonal_in").toDouble() },
                                                       { "width_px", p.value("width_px").toInt() }, { "height_px", p.value("height_px").toInt() } });
    }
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
    QString p = base + ".fdc2theme";
    for (int n = 2; QFileInfo::exists(p) && QFileInfo(p).absoluteFilePath() != QFileInfo(keepPath).absoluteFilePath(); ++n)
        p = base + "_" + QString::number(n) + ".fdc2theme";
    return p;
}

// ------------------------------------------------------------------ lists

// the screen a theme was made for joins this PC's screens, so it opens at its own size and resolution
void StudioBackend::adoptScreen(const ThemeDoc &d)
{
    const QJsonArray mm = d.layout.value("canvas_mm").toArray();
    m_core.profiles().adopt(d.manifest.value("designed_for").toString(), d.manifest.value("screen").toObject().toVariantMap(),
                            mm.at(0).toDouble(), mm.at(1).toDouble());
}

void StudioBackend::refresh()
{
    m_library.clear();
    const QDir lib(libraryDir());
    for (const QFileInfo &fi : lib.entryInfoList(ThemePackage::fileFilters(), QDir::Files, QDir::Name)) {
        ThemeDoc d;
        QString err;
        QVariantMap m;
        m["file"] = fi.absoluteFilePath();
        m["modified"] = fi.lastModified().toString("d MMM yyyy HH:mm");
        if (ThemePackage::read(fi.absoluteFilePath(), &d, &err)) {
            m["name"] = d.name();
            adoptScreen(d);
            const QVariantMap p = m_core.profiles().get(d.manifest.value("designed_for").toString());
            m["designedFor"] = p.isEmpty() ? d.manifest.value("designed_for").toString() : p.value("name").toString();
            m["problem"] = QString();
            const QString shots = m_studioDir + "/autosave/library", key = shots + "/" + fi.completeBaseName() + "_" + QString::number(fi.lastModified().toSecsSinceEpoch()) + ".png";
            if (!QFileInfo::exists(key)) {                  // its own picture, made small once
                for (auto it = d.files.constBegin(); it != d.files.constEnd(); ++it)
                    if (it.key().startsWith(QLatin1String("preview_"))) {
                        const QImage img = QImage::fromData(it.value());
                        if (!img.isNull()) { QDir().mkpath(shots); img.scaledToHeight(96, Qt::SmoothTransformation).save(key); }
                        break;
                    }
            }
            if (QFileInfo::exists(key)) { m["shot"] = QUrl::fromLocalFile(key).toString(); }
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

    // USB sticks: a pretend one, Windows drives other than C:, and Linux mount points
    m_usb.clear();
    const QString testStick = QDir::homePath() + "/FDC2-data/usb";       // a pretend stick, only for who made one
    if (QFileInfo(testStick).isDir())
        m_usb << QVariantMap{ { "path", testStick }, { "label", QStringLiteral("Test stick on this PC") } };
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
    if (!m_autosavedHere && QFileInfo::exists(autosaveFile()))      // the copy of the theme being worked on now is not lost work
        m_autosaveTime = QFileInfo(autosaveFile()).lastModified().toString("d MMM HH:mm");
    emit filesChanged();
}

// ------------------------------------------------------------------ open / convert

void StudioBackend::openDoc(const ThemeDoc &doc, const QString &path, const ThemeDoc &saved, const QString &msg)
{
    adoptScreen(doc);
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
    adoptScreen(d);
    if (ThemePackage::installCode(d, FDC2Core::codeDir(m_libRoot), false, true) && CodeWidgets::instance())
        CodeWidgets::instance()->rescan();          // code widgets it brings (each asks before it runs)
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
    setStatus(QStringLiteral("Showing ") + d.name() + QStringLiteral(" (click it again to open it)"));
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

ThemePackage::LegacySources StudioBackend::sources(FDC2Core &core)
{
    ThemeManager *tm = &core.theme();
    ThemePackage::LegacySources src;
    src.themesDir = core.config().themesDir();
    src.packagesRoot = core.config().packagesRoot();
    src.presetBlock = [tm](const QString &k) { return tm->presetTheme(k); };
    src.shapes = [](const QJsonObject &o) { return LayoutManager::shapesFromJson(o); };
    return src;
}

ThemeDoc StudioBackend::convertLegacy(FDC2Core &core, const QJsonObject &layoutFile, const QString &key,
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

QString StudioBackend::convertFolder(FDC2Core &core, const QString &headUnitDataDir, const QString &outDir,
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
        const QString out = outDir + "/" + ThemePackage::slug(k) + ".fdc2theme";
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

// intoFolder: straight into the folder that was picked; else into FDC2/themes on a stick, where the car looks first
QString StudioBackend::exportTo(const QString &folder, bool intoFolder)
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
    const QString root = folder.trimmed();
    if (root.isEmpty() || (!QDir(root).exists() && !root.startsWith(QDir::homePath() + "/FDC2-data/usb"))) {
        setStatus(QStringLiteral("Export: that folder does not exist: ") + root);
        return status();
    }
    const QString dir = intoFolder ? root : root + "/FDC2/themes";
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
        m_autosavedHere = true;
        qInfo("Studio: autosaved %s", qPrintable(docName()));
    } else {
        qWarning("Studio: autosave failed: %s", qPrintable(err));
    }
}

void StudioBackend::clearAutosave()
{
    QFile::remove(autosaveFile());
    m_autosaved = ThemeDoc();
    m_autosavedHere = false;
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

bool StudioBackend::eventFilter(QObject *o, QEvent *e)
{
    if (e->type() == QEvent::MouseButtonPress && o->isWindowType()) {
        m_lastPress = double(QDateTime::currentMSecsSinceEpoch());
        // a click outside a box that is being typed in finishes that box (its value is kept), and still does what it was clicked
        // for. Seen here, before the window hands it out, so nothing on the page is in the way of a drag
        if (auto *w = qobject_cast<QQuickWindow *>(o)) {
            QQuickItem *f = w->activeFocusItem();
            if (f && f->property("cursorPosition").isValid()
                && !QRectF(-10, -8, f->width() + 20, f->height() + 16).contains(f->mapFromScene(static_cast<QMouseEvent *>(e)->position())))
                f->setFocus(false);
        }
        emit pointerDown();
    }
    return QObject::eventFilter(o, e);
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

int StudioBackend::undoMark()
{
    syncFromCanvas();
    return int(m_undo.size());
}

void StudioBackend::undoJoin(int mark)
{
    syncFromCanvas();
    while (m_undo.size() > mark + 1)
        m_undo.removeLast();                        // the step at the mark holds how everything was before
    emit docChanged();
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

// the design moves to a screen of another shape exactly as the car or phone would show it there (screenfit.h)
void StudioBackend::fitTo(ThemeDoc *doc, const QVariantMap &from, const QVariantMap &to) const
{
    const double da = ScreenFit::aspectOf(from.value("width_mm").toDouble(), from.value("height_mm").toDouble(), from.value("id").toString());
    const double sa = ScreenFit::aspectOf(to.value("width_mm").toDouble(), to.value("height_mm").toDouble(), to.value("id").toString());
    QJsonObject L = doc->layout;
    QJsonArray items = L.value("items").toArray();
    if (L.value("stage").toString() != QLatin1String("free") || da <= 0 || sa <= 0)
        return;
    QJsonObject pal = doc->palettes, day = pal.value("day").toObject(), look = day.value("look").toObject();
    const QString bg = look.value("bg_picture").toString();
    const QVariantList at = items.toVariantList();
    const QVariantList r = ScreenFit::rects(at, da, sa, ScreenFit::hasPicture(at, !bg.isEmpty()));
    for (int i = 0; i < items.size(); ++i) {
        QJsonObject it = items.at(i).toObject();
        const QVariantMap m = r.at(i).toMap();
        for (const char *k : { "x", "y", "w", "h" })
            it.insert(QLatin1String(k), qRound(m.value(k).toDouble() * 100000) / 100000.0);
        items.replace(i, it);
    }
    L.insert("items", items);
    doc->layout = L;
    if (bg.isEmpty())
        return;
    for (auto f = doc->files.cbegin(); f != doc->files.cend(); ++f) {
        if (!f.key().startsWith(QLatin1String("art/pictures/")) || QFileInfo(f.key()).completeBaseName() != bg)
            continue;
        QByteArray bytes = f.value();
        QBuffer b(&bytes);
        QImageReader rd(&b);
        const QSize s = rd.size();
        if (s.isValid() && s.height() > 0) {
            look.insert("bg_pic_place", QJsonObject::fromVariantMap(ScreenFit::picturePlace(
                look.value("bg_pic_place").toObject().toVariantMap(), double(s.width()) / s.height(), da, sa)));
            day.insert("look", look);
            pal.insert("day", day);
            doc->palettes = pal;
        }
        break;
    }
}

void StudioBackend::setProfile(const QString &id)
{
    if (!hasDoc() || !m_core.profiles().has(id) || id == profileId())
        return;
    ThemeDoc next = m_doc;
    fitTo(&next, profile(), m_core.profiles().get(id));
    ThemePackage::updateSizes(&next, m_core.profiles().get(id));
    edit(next);
    setStatus(QStringLiteral("Canvas: ") + m_core.profiles().get(id).value("name").toString());
}

QVariantMap StudioBackend::madeFor() const
{
    const QJsonObject o = m_doc.manifest.value("made_for").toObject();
    const QString s = o.value("src").toString();
    return { { "src", s == QLatin1String("obd") || s == QLatin1String("can") ? s : QStringLiteral("all") }, { "year", o.value("year").toInt() }, { "speed", o.value("speed").toString() } };
}

static void putMadeFor(ThemeDoc *d, const QString &src, int year, const QString &speed)
{
    if (src != QLatin1String("obd") && src != QLatin1String("can")) { d->manifest.remove("made_for"); return; }
    QJsonObject o{ { "src", src } };
    if (src == QLatin1String("obd") && year > 0) o.insert("year", year);
    if (src == QLatin1String("obd") && !speed.isEmpty()) o.insert("speed", speed);
    d->manifest.insert("made_for", o);
}

void StudioBackend::setMadeFor(const QString &src, int year, const QString &speed)
{
    ThemeDoc next = m_doc;
    putMadeFor(&next, src, year, speed);
    if (!hasDoc() || next.manifest == m_doc.manifest)
        return;
    edit(next);
}

void StudioBackend::setVehicle(const QString &id)
{
    if (!hasDoc() || !m_core.vehicles().has(id) || id == vehicleId())
        return;
    ThemeDoc next = m_doc;
    next.manifest.insert("vehicle", id);
    if (madeFor().value("src") != QLatin1String("all"))                  // the new car has its own year
        putMadeFor(&next, madeFor().value("src").toString(), 0, QString());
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
    // most themes' night colours start as a copy of the day's (only the gauge backlight turns amber): say so, or Night looks broken
    QJsonObject dayC = m_doc.palettes.value("day").toObject().value("colours").toObject(), nightC = m_doc.palettes.value("night").toObject().value("colours").toObject();
    dayC.remove("backlight"); nightC.remove("backlight");
    setStatus(on && dayC == nightC ? QStringLiteral("Night view: this theme's night colours are the same as its day ones so far. Change a colour now to make them different")
              : on ? QStringLiteral("Night view: colour changes now go to the night palette")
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

void StudioBackend::newTheme(double diagonalIn, int widthPx, int heightPx, const QString &colourSet, const QString &vehicleId, const QString &src, int year, const QString &speed)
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
    ThemeDoc d = ThemePackage::newBlank(QStringLiteral("Untitled theme"), sp.get(pid), car, day);
    putMadeFor(&d, src, year, speed);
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

int StudioBackend::canvasRoundTrip(FDC2Core &core, const QString &file)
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
