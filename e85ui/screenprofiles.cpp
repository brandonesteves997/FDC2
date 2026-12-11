#include "screenprofiles.h"

#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSaveFile>
#include <QtMath>

namespace {
QVariantMap readMap(const QString &path)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly))
        return QVariantMap();
    const QJsonDocument d = QJsonDocument::fromJson(f.readAll());
    return d.isObject() ? d.object().toVariantMap() : QVariantMap();
}

QString slug(const QString &s)
{
    QString out = s.toLower();
    out.replace(QRegularExpression(QStringLiteral("[^a-z0-9.]+")), QStringLiteral("-"));
    out.replace(QRegularExpression(QStringLiteral("^-+|-+$")), QString());
    return out.isEmpty() ? QStringLiteral("screen") : out;
}

double round1(double v) { return qRound(v * 10.0) / 10.0; }
} // namespace

// ---------------------------------------------------------------- screen profiles

ScreenProfiles::ScreenProfiles(const QString &dataDir, QObject *parent)
    : QObject(parent), m_dir(dataDir + QStringLiteral("/profiles"))
{
    reload();
}

void ScreenProfiles::computeMm(double diagonalIn, int widthPx, int heightPx, double *widthMm, double *heightMm)
{
    const double diag = diagonalIn * 25.4;
    const double px = qSqrt(double(widthPx) * widthPx + double(heightPx) * heightPx);
    const double k = px > 0 ? diag / px : 0.0;
    *widthMm = round1(widthPx * k);
    *heightMm = round1(heightPx * k);
}

QString ScreenProfiles::shapeClass(int widthPx, int heightPx)
{
    if (widthPx <= 0 || heightPx <= 0)
        return QStringLiteral("16:9");
    const double a = double(widthPx) / heightPx;
    if (a < 1.0)
        return QStringLiteral("portrait");
    if (a >= 3.0)
        return QStringLiteral("ultrawide");
    if (a >= 2.4)
        return QStringLiteral("8:3");
    return QStringLiteral("16:9");
}

QVariantMap ScreenProfiles::normalise(const QVariantMap &raw, bool custom) const
{
    QVariantMap m;
    const int w = raw.value("width_px").toInt();
    const int h = raw.value("height_px").toInt();
    const double diag = raw.value("diagonal_in").toDouble();
    double wmm = 0, hmm = 0;
    const QVariantList act = raw.value("active_mm").toList();
    if (act.size() == 2) {
        wmm = act.at(0).toDouble();
        hmm = act.at(1).toDouble();
    }
    if (wmm <= 0 || hmm <= 0)
        computeMm(diag, w, h, &wmm, &hmm);
    m["id"] = raw.value("id").toString();
    m["name"] = raw.value("name").toString().isEmpty() ? m.value("id").toString() : raw.value("name").toString();
    m["diagonal_in"] = diag;
    m["width_px"] = w;
    m["height_px"] = h;
    m["width_mm"] = wmm;
    m["height_mm"] = hmm;
    m["rotation"] = raw.value("rotation").toInt();
    QVariantMap ins = raw.value("safe_inset_mm").toMap();
    for (const char *k : { "top", "right", "bottom", "left" })
        if (!ins.contains(k))
            ins.insert(k, 0.0);
    m["inset_mm"] = ins;
    m["viewing_mm"] = raw.value("viewing_mm", 750).toDouble();
    m["touch"] = raw.value("touch", QStringLiteral("auto")).toString();
    m["shape"] = shapeClass(w, h);
    m["custom"] = custom;
    m["px_per_mm"] = wmm > 0 ? w / wmm : 0.0;
    return m;
}

void ScreenProfiles::reload()
{
    QMap<QString, QVariantMap> byId;
    QStringList order;
    auto load = [&](const QString &dir, bool custom) {
        const QStringList files = QDir(dir).entryList(QStringList() << "*.json", QDir::Files, QDir::Name);
        for (const QString &fn : files) {
            const QVariantMap raw = readMap(dir + "/" + fn);
            const QVariantMap m = normalise(raw, custom);
            const QString id = m.value("id").toString();
            if (id.isEmpty() || m.value("width_px").toInt() < 100 || m.value("height_px").toInt() < 100) {
                qWarning("Profiles: %s/%s is not a valid screen profile - skipped", qPrintable(dir), qPrintable(fn));
                continue;
            }
            if (!byId.contains(id))
                order << id;
            byId.insert(id, m);
        }
    };
    load(QStringLiteral(":/e85data/profiles"), false);
    load(m_dir, true);
    // the owner's 14in bar first, then the other shipped ones, then the user's own
    order.removeAll(defaultId());
    if (byId.contains(defaultId()))
        order.prepend(defaultId());
    m_list.clear();
    for (const QString &id : std::as_const(order))
        m_list << byId.value(id);
    emit changed();
}

bool ScreenProfiles::has(const QString &id) const
{
    return !get(id).isEmpty();
}

QVariantMap ScreenProfiles::get(const QString &id) const
{
    for (const QVariant &v : m_list)
        if (v.toMap().value("id").toString() == id)
            return v.toMap();
    return QVariantMap();
}

QVariantMap ScreenProfiles::preview(double diagonalIn, int widthPx, int heightPx, double widthMm, double heightMm) const
{
    QVariantMap raw;
    raw["id"] = QStringLiteral("preview");
    raw["diagonal_in"] = diagonalIn;
    raw["width_px"] = widthPx;
    raw["height_px"] = heightPx;
    if (widthMm > 0 && heightMm > 0)
        raw["active_mm"] = QVariantList{ widthMm, heightMm };
    return normalise(raw, true);
}

QString ScreenProfiles::addCustom(const QString &name, double diagonalIn, int widthPx, int heightPx,
                                  double widthMm, double heightMm, double insetMm)
{
    m_error.clear();
    if (diagonalIn < 3.0 || diagonalIn > 40.0)
        m_error = QStringLiteral("Diagonal must be between 3 and 40 inches");
    else if (widthPx < 320 || heightPx < 200 || widthPx > 8192 || heightPx > 8192)
        m_error = QStringLiteral("Resolution must be between 320 x 200 and 8192 x 8192");
    else if ((widthMm > 0) != (heightMm > 0))
        m_error = QStringLiteral("Give both width and height in mm, or neither");
    if (!m_error.isEmpty()) {
        emit changed();
        return QString();
    }
    const QString base = slug(QStringLiteral("custom-%1in-%2x%3").arg(diagonalIn).arg(widthPx).arg(heightPx));
    QString id = base;
    for (int n = 2; has(id); ++n)
        id = base + "-" + QString::number(n);

    double wmm = widthMm, hmm = heightMm;
    if (wmm <= 0 || hmm <= 0)
        computeMm(diagonalIn, widthPx, heightPx, &wmm, &hmm);
    const double ins = qBound(0.0, insetMm, 30.0);
    QJsonObject o;
    o["id"] = id;
    o["name"] = name.trimmed().isEmpty() ? QStringLiteral("%1in %2x%3").arg(diagonalIn).arg(widthPx).arg(heightPx) : name.trimmed();
    o["diagonal_in"] = diagonalIn;
    o["width_px"] = widthPx;
    o["height_px"] = heightPx;
    o["active_mm"] = QJsonArray{ round1(wmm), round1(hmm) };
    o["rotation"] = 0;
    o["safe_inset_mm"] = QJsonObject{ { "top", ins }, { "right", ins }, { "bottom", ins }, { "left", ins } };
    o["touch"] = QStringLiteral("auto");
    o["edid_match"] = QJsonObject();
    o["viewing_mm"] = 750;
    QDir().mkpath(m_dir);
    QSaveFile f(m_dir + "/" + id + ".json");
    if (!f.open(QIODevice::WriteOnly)) {
        m_error = QStringLiteral("Cannot write ") + m_dir;
        emit changed();
        return QString();
    }
    f.write(QJsonDocument(o).toJson());
    if (!f.commit()) {
        m_error = QStringLiteral("Cannot save the profile");
        emit changed();
        return QString();
    }
    qInfo("Profiles: added %s", qPrintable(id));
    reload();
    return id;
}

// ---------------------------------------------------------------- car profiles

VehicleProfiles::VehicleProfiles(const QString &dataDir, QObject *parent) : QObject(parent)
{
    QMap<QString, QVariantMap> byId;
    const QStringList dirs{ QStringLiteral(":/e85data/vehicles"), QString(dataDir + QStringLiteral("/vehicles")) };
    for (const QString &dir : dirs) {
        const QStringList files = QDir(dir).entryList(QStringList() << "*.json", QDir::Files, QDir::Name);
        for (const QString &fn : files) {
            const QVariantMap m = readMap(dir + "/" + fn);
            if (!m.value("id").toString().isEmpty())
                byId.insert(m.value("id").toString(), m);
        }
    }
    if (byId.contains(defaultId()))
        m_list << byId.take(defaultId());
    for (const QVariantMap &m : std::as_const(byId))
        m_list << m;
}

QVariantMap VehicleProfiles::get(const QString &id) const
{
    for (const QVariant &v : m_list)
        if (v.toMap().value("id").toString() == id)
            return v.toMap();
    return QVariantMap();
}
