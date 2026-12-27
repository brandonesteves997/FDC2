// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "codewidget.h"
#include "obdreader.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QQmlAbstractUrlInterceptor>
#include <QQmlNetworkAccessManagerFactory>
#include <QRegularExpression>
#include <QSaveFile>

CodeWidgets *CodeWidgets::s_self = nullptr;

namespace {
constexpr qint64 kMaxFile = 4 * 1024 * 1024, kMaxAll = 12 * 1024 * 1024;
const QStringList kKinds{ "qml", "js", "json", "png", "jpg", "jpeg", "svg", "txt", "md" };

QString readText(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString();
}
// nothing on the network, whatever address it asks for
class NoReply : public QNetworkReply
{
public:
    explicit NoReply(QObject *p) : QNetworkReply(p)
    {
        open(QIODevice::ReadOnly);
        setError(QNetworkReply::ContentAccessDenied, QStringLiteral("widgets have no network"));
        setFinished(true);
        QMetaObject::invokeMethod(this, "finished", Qt::QueuedConnection);
    }
    void abort() override {}
protected:
    qint64 readData(char *, qint64) override { return -1; }
};
class NoNet : public QNetworkAccessManager
{
public:
    using QNetworkAccessManager::QNetworkAccessManager;
protected:
    QNetworkReply *createRequest(Operation, const QNetworkRequest &, QIODevice *) override { return new NoReply(this); }
};
class NoNetFactory : public QQmlNetworkAccessManagerFactory
{
public:
    QNetworkAccessManager *create(QObject *parent) override { return new NoNet(parent); }
};
// only the widget's own folder and Qt Quick itself can be opened
class Fence : public QQmlAbstractUrlInterceptor
{
public:
    Fence(const QString &dir, const QStringList &imports) : m_dir(QDir(dir).canonicalPath() + "/"), m_imports(imports) {}
    QUrl intercept(const QUrl &url, DataType) override
    {
        const QString s = url.isLocalFile() ? url.toLocalFile() : (url.scheme() == QLatin1String("qrc") || url.scheme() == QLatin1String("assets") ? ":" + url.path() : url.toString());
        if (url.isEmpty() || url.scheme() == QLatin1String("data"))
            return url;
        const QString c = QDir::cleanPath(s);
        if (c.startsWith(m_dir) || c + "/" == m_dir)
            return url;
        static const QRegularExpression qt(QStringLiteral("(^|/)(QtQuick|QtQml)(\\.2)?(/(Window|Models|WorkerScript|Base))*(\\.\\d+)*/[^/]+$"));
        if (qt.match(c).hasMatch()) {
            for (const QString &i : m_imports)
                if (c.startsWith(QDir::cleanPath(i)))
                    return url;
            if (c.startsWith(QLatin1String(":/")))
                return url;
        }
        return QUrl();
    }
private:
    QString m_dir;
    QStringList m_imports;
};
struct Closed : QQmlEngine {                                       // the engine with its fence, destroyed together
    explicit Closed(const QString &dir) : fence(dir, importPathList() << pluginPathList()) { addUrlInterceptor(&fence); setNetworkAccessManagerFactory(&net); setOutputWarningsToStandardError(true); }
    ~Closed() override { removeUrlInterceptor(&fence); }
    Fence fence;
    NoNetFactory net;
};
} // namespace

bool CodeWidgets::goodId(const QString &id)
{
    static const QRegularExpression rx(QStringLiteral("^[A-Za-z0-9][A-Za-z0-9 _-]{0,47}$"));
    return rx.match(id).hasMatch();
}

CodeWidgets::CodeWidgets(const QString &folder, const QString &okFile, QObject *vehicle, QObject *config, QObject *parent)
    : QObject(parent), m_folder(folder), m_okFile(okFile), m_vehicle(vehicle), m_config(config)
{
    s_self = this;
    m_ok = readText(okFile).split('\n', Qt::SkipEmptyParts);
    m_timer.setInterval(50);                                       // 20 times a second is plenty for a gauge
    connect(&m_timer, &QTimer::timeout, this, &CodeWidgets::tick);
    tick();
    rescan();
}

void CodeWidgets::setFolder(const QString &folder) { m_folder = folder; rescan(); }

void CodeWidgets::want(bool on)
{
    m_users += on ? 1 : -1;
    if (m_users > 0) m_timer.start(); else m_timer.stop();
}

void CodeWidgets::tick()
{
    static const char *plain[] = { "rpm", "coolant", "oil", "fuel", "volt", "throttle", "boost", "load", "iat", "maf", "timing", "steer", "ignition", "extTemp",
                                   "gLat", "gLong", "sport", "brake", "handbrake", "reverse", "lowBeam", "highBeam", "fogLight", "leftInd", "rightInd",
                                   "doorDriver", "doorPass", "locked", "mil", "overheat", "cruise" };
    if (!m_vehicle)
        return;
    for (const char *k : plain) {
        const QVariant v = m_vehicle->property(k);
        if (v.isValid() && m_car.value(QLatin1String(k)) != v)
            m_car.insert(QLatin1String(k), v);
    }
    const bool kmh = m_config && m_config->property("speedUnit").toString() == QLatin1String("kmh");
    const double sp = m_vehicle->property("speedMph").toDouble() * (kmh ? 1.609344 : 1.0);
    if (m_car.value("speed").toDouble() != sp || !m_car.contains("speed")) m_car.insert("speed", sp);
    const QString un = kmh ? QStringLiteral("km/h") : QStringLiteral("mph");
    if (m_car.value("speedUnit").toString() != un) m_car.insert("speedUnit", un);
    const bool live = !m_vehicle->property("canStale").toBool();
    if (!m_car.contains("live") || m_car.value("live").toBool() != live) m_car.insert("live", live);
}

QByteArray CodeWidgets::hashOf(const QString &dir)
{
    QCryptographicHash h(QCryptographicHash::Sha256);
    for (const QFileInfo &fi : QDir(dir).entryInfoList(QDir::Files, QDir::Name)) {
        QFile f(fi.absoluteFilePath());
        if (!f.open(QIODevice::ReadOnly))
            continue;
        h.addData(fi.fileName().toUtf8());
        h.addData(QByteArray::number(fi.size()));
        h.addData(f.readAll());
    }
    return h.result().toHex();
}

QString CodeWidgets::check(const QString &dir)
{
    if (!QFileInfo::exists(dir + "/Widget.qml"))
        return QStringLiteral("It has no Widget.qml");
    QJsonParseError e;
    const QJsonDocument j = QJsonDocument::fromJson(readText(dir + "/widget.json").toUtf8(), &e);
    if (!j.isObject())
        return QFileInfo::exists(dir + "/widget.json") ? QStringLiteral("widget.json has a mistake in it: ") + e.errorString() : QStringLiteral("It has no widget.json");
    qint64 all = 0;
    static const QRegularExpression imp(QStringLiteral("^\\s*\\.?import\\s+(\\S+)"), QRegularExpression::MultilineOption);
    static const QRegularExpression okImp(QStringLiteral("^(QtQuick|QtQml|\"[A-Za-z0-9_-]+\\.js\")$"));
    static const QRegularExpression never(QStringLiteral("XMLHttpRequest|WebSocket|LocalStorage|openUrlExternally|createQmlObject|\\beval\\b|new\\s+Function|\\bcreateComponent\\b|\\bconstructor\\b|\\bWindow\\b|\\bQt\\s*\\["));
    for (const QFileInfo &fi : QDir(dir).entryInfoList(QDir::Files, QDir::Name)) {
        all += fi.size();
        const QString x = fi.suffix().toLower();
        if (!kKinds.contains(x))
            return fi.fileName() + QStringLiteral(" is not a kind of file a widget can have");
        if (fi.size() > kMaxFile || all > kMaxAll)
            return QStringLiteral("Its files are too big (4 MB each, 12 MB together)");
        if (x != QLatin1String("qml") && x != QLatin1String("js"))
            continue;
        const QString t = readText(fi.absoluteFilePath());
        for (auto it = imp.globalMatch(t); it.hasNext(); ) {
            const QString what = it.next().captured(1).remove(';');
            if (!okImp.match(what).hasMatch())
                return fi.fileName() + QStringLiteral(" imports ") + what + QStringLiteral(": only QtQuick and .js files beside it work");
        }
        const auto m = never.match(t);
        if (m.hasMatch())
            return fi.fileName() + QStringLiteral(" uses ") + m.captured(0) + QStringLiteral(", which widgets cannot");
    }
    return QString();
}

QStringList CodeWidgets::brought(const QString &folder)
{
    QFile f(folder + "/.from_themes");
    if (!f.open(QIODevice::ReadOnly))
        return {};
    return QString::fromUtf8(f.readAll()).split('\n', Qt::SkipEmptyParts);
}

void CodeWidgets::setBrought(const QString &folder, const QStringList &names, bool on)
{
    QStringList l = brought(folder);
    for (const QString &n : names)
        if (on != l.contains(n)) { if (on) l << n; else l.removeAll(n); }
    QFile f(folder + "/.from_themes");
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate))
        f.write(l.join('\n').toUtf8() + '\n');
}

void CodeWidgets::rescan()
{
    const QStringList came = brought(m_folder);
    QVariantList out;
    for (const QFileInfo &fi : QDir(m_folder).entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name)) {
        const QString id = fi.fileName(), dir = fi.absoluteFilePath();
        if (!QFileInfo::exists(dir + "/Widget.qml") && !QFileInfo::exists(dir + "/widget.json"))
            continue;
        QVariantMap m = QJsonDocument::fromJson(readText(dir + "/widget.json").toUtf8()).object().toVariantMap();
        QStringList reads;                                             // the car readings its code uses (car.rpm ...)
        static const QRegularExpression carRe(QStringLiteral("\\bcar\\.([A-Za-z]+)"));
        for (const QFileInfo &q : QDir(dir).entryInfoList({ "*.qml", "*.js" }, QDir::Files)) {
            const QString t = readText(q.absoluteFilePath());
            for (auto it = carRe.globalMatch(t); it.hasNext(); ) {
                const QString k = it.next().captured(1);
                if (!reads.contains(k) && ObdReader::speedOf(k) >= 0) reads << k;
            }
        }
        const QString hash = QString::fromLatin1(hashOf(dir));
        out << QVariantMap{ { "id", id }, { "name", m.value("name").toString().isEmpty() ? id : m.value("name").toString().left(60) },
                            { "about", m.value("about").toString().left(200) }, { "author", m.value("author").toString().left(60) },
                            { "settings", m.value("settings") }, { "reads", reads }, { "problem", goodId(id) ? check(dir) : QStringLiteral("Use letters, numbers, spaces, - and _ in its folder's name") },
                            { "hash", hash }, { "allowed", all() || m_ok.contains(hash) }, { "dir", dir }, { "brought", came.contains(id) } };
    }
    m_list = out;
    ++m_stamp;
    emit changed();
}

QVariantMap CodeWidgets::info(const QString &id) const
{
    for (const QVariant &v : m_list)
        if (v.toMap().value("id").toString() == id)
            return v.toMap();
    return {};
}

bool CodeWidgets::allowed(const QString &id) const { return info(id).value("allowed").toBool(); }

void CodeWidgets::allow(const QString &id, bool on)
{
    const QString h = info(id).value("hash").toString();
    if (h.isEmpty())
        return;
    m_ok.removeAll(h);
    if (on) m_ok << h;
    save();
    rescan();
}

void CodeWidgets::setAll(bool on)
{
    if (on == all() && (on || answered())) return;
    if (on) m_ok = QStringList{ QStringLiteral("all") };
    else m_ok = QStringList{ QStringLiteral("asked") };             // off is off: the ones allowed one by one before stop too
    save();
    rescan();
}

void CodeWidgets::setAnswered()
{
    if (answered()) return;
    m_ok << QStringLiteral("asked");
    save();
    emit changed();
}

void CodeWidgets::save()
{
    QDir().mkpath(QFileInfo(m_okFile).absolutePath());
    QSaveFile f(m_okFile);
    if (f.open(QIODevice::WriteOnly)) { f.write(m_ok.join('\n').toUtf8() + '\n'); f.commit(); }
}

// ------------------------------------------------------------------ the item
CodeWidget::CodeWidget(QQuickItem *parent) : QQuickItem(parent)
{
    setClip(true);                                                 // it stays inside its own space
    if (CodeWidgets::instance())
        connect(CodeWidgets::instance(), &CodeWidgets::changed, this, [this] { if (isComponentComplete()) load(); });
}
CodeWidget::~CodeWidget() { unload(); }
void CodeWidget::componentComplete() { QQuickItem::componentComplete(); load(); }
void CodeWidget::setWid(const QString &w) { if (w == m_wid) return; m_wid = w; emit widChanged(); if (isComponentComplete()) load(); }
void CodeWidget::setSettings(const QVariantMap &m) { if (m == m_settings) return; m_settings = m; fill(); emit settingsChanged(); }
void CodeWidget::setLook(const QVariantMap &m) { if (m == m_look) return; m_look = m; fill(); emit lookChanged(); }
void CodeWidget::set(const QString &s, const QString &p) { if (s == m_state && p == m_problem) return; m_state = s; m_problem = p; emit stateChanged2(); }
void CodeWidget::geometryChange(const QRectF &n, const QRectF &o) { QQuickItem::geometryChange(n, o); if (m_item) m_item->setSize(n.size()); }

void CodeWidget::unload()
{
    delete m_item; m_item = nullptr;
    m_engine.reset(); m_set.reset(); m_lk.reset(); m_loaded.clear();
    if (m_counted && CodeWidgets::instance()) CodeWidgets::instance()->want(false);
    m_counted = false;
}

void CodeWidget::fill()
{
    if (m_set) {
        const QVariantMap i = CodeWidgets::instance()->info(m_wid);
        for (const QVariant &v : i.value("settings").toList()) {   // its standard values, then what the theme sets
            const QVariantMap s = v.toMap();
            const QString k = s.value("k").toString();
            if (!k.isEmpty()) { const QVariant now = m_settings.value(k, s.value("std")); if (m_set->value(k) != now) m_set->insert(k, now); }
        }
    }
    if (m_lk)
        for (auto it = m_look.cbegin(); it != m_look.cend(); ++it)
            if (m_lk->value(it.key()) != it.value()) m_lk->insert(it.key(), it.value());
}

void CodeWidget::load()
{
    CodeWidgets *all = CodeWidgets::instance();
    const QVariantMap i = all ? all->info(m_wid) : QVariantMap();
    if (i.isEmpty()) { unload(); set(QStringLiteral("missing")); return; }
    if (!i.value("problem").toString().isEmpty()) { unload(); set(QStringLiteral("error"), i.value("problem").toString()); return; }
    if (!i.value("allowed").toBool()) { unload(); set(QStringLiteral("blocked")); return; }
    const QByteArray key = m_wid.toUtf8() + i.value("hash").toByteArray();
    if (key == m_loaded) return;                                   // already running, unchanged
    unload();
    const QString dir = i.value("dir").toString();
    m_engine = std::make_unique<Closed>(dir);
    m_set = std::make_unique<QQmlPropertyMap>();
    m_lk = std::make_unique<QQmlPropertyMap>();
    fill();
    m_engine->rootContext()->setContextProperty("car", all->car());
    m_engine->rootContext()->setContextProperty("look", m_lk.get());
    m_engine->rootContext()->setContextProperty("settings", m_set.get());
    QQmlEngine::setObjectOwnership(all->car(), QQmlEngine::CppOwnership);
    QQmlComponent c(m_engine.get(), QUrl::fromLocalFile(dir + "/Widget.qml"));
    QObject *o = c.isReady() ? c.create() : nullptr;
    m_item = qobject_cast<QQuickItem *>(o);
    if (!m_item) {
        delete o;
        QString why = c.errors().isEmpty() ? QStringLiteral("Widget.qml must start with an Item") : c.errors().first().description() + QStringLiteral(" (line %1)").arg(c.errors().first().line());
        unload(); set(QStringLiteral("error"), why); return;
    }
    QQmlEngine::setObjectOwnership(m_item, QQmlEngine::CppOwnership);
    m_item->setParentItem(this);
    m_item->setPosition(QPointF(0, 0));
    m_item->setSize(size());
    m_loaded = key;
    m_counted = true;
    all->want(true);
    set(QStringLiteral("ok"));
}
