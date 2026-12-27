// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "themepackage.h"
#include "codewidget.h"

#include "fdc2core.h"
#include "fdc2zip.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSet>

namespace {
const QStringList kGeomKeys{ "id", "type", "region", "weight", "x", "y", "w", "h", "z" };
const QStringList kArtFolders{ "dials", "needles", "info", "pictures", "fonts" };   // S3g: pictures/ for Picture items; fonts/ for a theme's own lettering
const QStringList kArtSuffixes{ "svg", "png", "jpg", "jpeg", "ttf", "otf" };

// places and sizes are kept to 0.003 mm on a 14 inch screen, so a 0.1 mm nudge is recorded, undone and saved
double r5(double v) { return qRound(v * 100000.0) / 100000.0; }
double r1(double v) { return qRound(v * 10.0) / 10.0; }

QJsonObject parseObject(const QByteArray &b, bool *ok)
{
    QJsonParseError e;
    const QJsonDocument d = QJsonDocument::fromJson(b, &e);
    *ok = d.isObject();
    return d.object();
}

QByteArray pretty(const QJsonObject &o) { return QJsonDocument(o).toJson(QJsonDocument::Indented); }

// Reflow priority (1 = kept longest when a screen is small). Used by the reflow engine later.
int priorityFor(const QString &type)
{
    static const QStringList p1{ "speed", "rpm", "lamps" };
    static const QStringList p2{ "coolant", "oil", "fuel", "gear", "carplay" };
    if (p1.contains(type))
        return 1;
    if (p2.contains(type))
        return 2;
    return 3;
}

// Spec zones: top, bottom, middle, left, right (inner / outer split arrives with the S2 layout tools).
QString zoneFor(const QString &region, double x, double y, double w, double h)
{
    if (region == "top" || region == "bottom" || region == "left" || region == "right")
        return region;
    const double cx = x + w / 2, cy = y + h / 2;
    if (cx < 0.33)
        return QStringLiteral("left");
    if (cx > 0.67)
        return QStringLiteral("right");
    if (cy < 0.33)
        return QStringLiteral("top");
    if (cy > 0.67)
        return QStringLiteral("bottom");
    return QStringLiteral("middle");
}

QJsonObject derivedNight(const QJsonObject &day)
{
    // what the Head Unit does today at night when the theme names no night twin: the backlight turns BMW amber
    QJsonObject n = day;
    QJsonObject c = n.value("colours").toObject();
    c.insert("backlight", QStringLiteral("#FF6B00"));
    n.insert("colours", c);
    n.insert("derived", QStringLiteral("amber backlight"));
    return n;
}
} // namespace

namespace ThemePackage {

QStringList fileFilters() { return { QStringLiteral("*.fdc2theme"), QStringLiteral("*.e85theme") }; }
QString headUnitVersion() { return QStringLiteral(FDC2_HU_VERSION); }

QString slug(const QString &name)
{
    QString s = name.toLower();
    s.replace(QRegularExpression(QStringLiteral("[^a-z0-9]+")), QStringLiteral("_"));
    s.replace(QRegularExpression(QStringLiteral("^_+|_+$")), QString());
    if (s.size() > 40)
        s = s.left(40);
    return s.isEmpty() ? QStringLiteral("theme") : s;
}

bool readBytes(const QByteArray &zip, ThemeDoc *doc, QString *error)
{
    QMap<QString, QByteArray> entries;
    if (!fdc2zip::readQt(zip, &entries, error))
        return false;
    ThemeDoc d;
    for (auto it = entries.cbegin(); it != entries.cend(); ++it) {
        const QString &n = it.key();
        bool ok = true;
        if (n == "manifest.json")
            d.manifest = parseObject(it.value(), &ok);
        else if (n == "layout.json")
            d.layout = parseObject(it.value(), &ok);
        else if (n == "palettes.json")
            d.palettes = parseObject(it.value(), &ok);
        else if (n.startsWith("widgets/") && n.endsWith(".json") && n.count('/') == 1)
            d.widgets.insert(n.mid(8, n.size() - 13), parseObject(it.value(), &ok));
        else
            d.files.insert(n, it.value());
        if (!ok) {
            if (error)
                *error = QStringLiteral("damaged theme file (%1 is not valid JSON)").arg(n);
            return false;
        }
    }
    if (d.manifest.isEmpty()) {
        if (error)
            *error = QStringLiteral("not a theme file (no manifest.json)");
        return false;
    }
    *doc = d;
    return true;
}

bool read(const QString &path, ThemeDoc *doc, QString *error)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) {
        if (error)
            *error = QStringLiteral("cannot open ") + path;
        return false;
    }
    return readBytes(f.readAll(), doc, error);
}

QByteArray toBytes(const ThemeDoc &doc)
{
    QMap<QString, QByteArray> e = doc.files;
    e.insert("manifest.json", pretty(doc.manifest));
    e.insert("layout.json", pretty(doc.layout));
    e.insert("palettes.json", pretty(doc.palettes));
    for (auto it = doc.widgets.cbegin(); it != doc.widgets.cend(); ++it)
        e.insert("widgets/" + it.key() + ".json", pretty(it.value()));
    return fdc2zip::writeQt(e);
}

bool write(const QString &path, const ThemeDoc &doc, QString *error)
{
    QDir().mkpath(QFileInfo(path).absolutePath());
    QSaveFile f(path);                       // atomic: never a half-written theme
    if (!f.open(QIODevice::WriteOnly)) {
        if (error)
            *error = QStringLiteral("cannot write ") + path;
        return false;
    }
    f.write(toBytes(doc));
    if (!f.commit()) {
        if (error)
            *error = QStringLiteral("cannot save ") + path;
        return false;
    }
    return true;
}

QStringList problems(const ThemeDoc &doc, bool allowEmpty)
{
    QStringList p;
    if (doc.manifest.isEmpty()) {
        p << QStringLiteral("no manifest");
        return p;
    }
    const int fv = doc.manifest.value("format_version").toInt();
    if (fv > kFormatVersion)
        p << QStringLiteral("Needs update: made for a newer Head Unit (theme format %1, this unit reads %2)").arg(fv).arg(kFormatVersion);
    else if (fv < 2)
        p << QStringLiteral("unknown theme format %1").arg(fv);
    if (doc.layout.value("items").toArray().isEmpty() && !allowEmpty)
        p << QStringLiteral("the theme has no items");
    if (!doc.palettes.value("day").isObject())
        p << QStringLiteral("the theme has no day colours");
    return p;
}

void updateSizes(ThemeDoc *doc, const QVariantMap &profile)
{
    const double W = profile.value("width_mm").toDouble();
    const double H = profile.value("height_mm").toDouble();
    if (W <= 0 || H <= 0)
        return;
    QJsonObject L = doc->layout;
    L.insert("canvas_mm", QJsonArray{ r1(W), r1(H) });
    QJsonArray items;
    for (const QJsonValue &v : L.value("items").toArray()) {
        QJsonObject it = v.toObject();
        const double x = it.value("x").toDouble(), y = it.value("y").toDouble();
        const double w = it.value("w").toDouble(), h = it.value("h").toDouble();
        const double wmm = w * W, hmm = h * H;
        it.insert("size_mm", QJsonArray{ r1(wmm), r1(hmm) });
        // reflow defaults: may shrink to 60 % or grow to 150 % before items collapse into the menu
        it.insert("min_mm", QJsonArray{ r1(wmm * 0.6), r1(hmm * 0.6) });
        it.insert("max_mm", QJsonArray{ r1(wmm * 1.5), r1(hmm * 1.5) });
        if (!it.contains("priority"))
            it.insert("priority", priorityFor(it.value("type").toString()));
        it.insert("zone", zoneFor(it.value("region").toString(), x, y, w, h));
        items.append(it);
    }
    L.insert("items", items);
    doc->layout = L;
    QJsonObject m = doc->manifest;
    m.insert("designed_for", profile.value("id").toString());
    doc->manifest = m;
}

ThemeDoc fromLegacy(const QJsonObject &v1In, const QString &key, const LegacySources &src,
                    const QVariantMap &profile, const QString &vehicleId, const QString &author)
{
    ThemeDoc d;
    // 1. make every widget id explicit and unique (the same rule the Head Unit uses when it loads)
    QJsonObject v1 = v1In;
    QJsonArray ws;
    QSet<QString> used;
    int n = 0;
    for (const QJsonValue &v : v1.value("widgets").toArray()) {
        ++n;
        QJsonObject w = v.toObject();
        const QString type = w.value("type").toString();
        QString id = w.value("id").toString(type + QString::number(n));
        while (used.contains(id))
            id += "_" + QString::number(n);
        used.insert(id);
        w.insert("id", id);
        ws.append(w);
    }
    v1.insert("widgets", ws);

    // 2. rectangles of every item as fractions of the stage, exactly as the Head Unit lays them out
    QHash<QString, QVariantMap> rects;
    if (src.shapes)
        for (const QVariant &s : src.shapes(v1)) {
            const QVariantMap m = s.toMap();
            rects.insert(m.value("id").toString(), m);
        }

    const QString stage = v1.value("stage").toString() == "free" ? QStringLiteral("free") : QStringLiteral("grid");
    QJsonArray items;
    for (const QJsonValue &v : std::as_const(ws)) {
        const QJsonObject w = v.toObject();
        const QString id = w.value("id").toString();
        if (!rects.contains(id))
            continue;                                   // unknown type: the Head Unit skips it too
        const QVariantMap r = rects.value(id);
        QJsonObject it;
        it.insert("id", id);
        it.insert("type", w.value("type").toString());
        it.insert("region", w.value("region").toString(stage == "free" ? "free" : "right"));
        it.insert("weight", w.value("weight").toDouble(1.0));
        it.insert("x", r5(r.value("x").toDouble()));
        it.insert("y", r5(r.value("y").toDouble()));
        it.insert("w", r5(r.value("w").toDouble()));
        it.insert("h", r5(r.value("h").toDouble()));
        it.insert("z", w.value("z").toInt(0));
        items.append(it);
        QJsonObject look = w;
        for (const QString &k : kGeomKeys)
            look.remove(k);
        d.widgets.insert(id, look);
    }
    QJsonObject L;
    L.insert("frame", QStringLiteral("stage"));     // fractions are of the area the widgets are drawn in
    L.insert("stage", stage);
    L.insert("wing_fraction", v1.value("wing_fraction").toDouble(0.30));
    L.insert("items", items);
    d.layout = L;

    // 3. colours: day = the theme block; night = its night twin, else the Head Unit's amber night look
    QJsonObject day = v1.value("theme").toObject();
    if (day.isEmpty() && src.presetBlock)
        day = src.presetBlock(QStringLiteral("amber"));
    QJsonObject night;
    const QString twin = day.value("look").toObject().value("night_theme").toString();
    if (!twin.isEmpty() && src.presetBlock) {
        night = src.presetBlock(twin);
        night.insert("source", QString("night_theme " + twin));
    }
    if (night.isEmpty())
        night = derivedNight(day);
    d.palettes = QJsonObject{ { "day", day }, { "night", night } };

    // 4. the theme's own pictures (dials, needles, info) from its graphics folder
    const QString g = day.value("graphics").toString();
    if (!g.isEmpty() && !src.themesDir.isEmpty()) {
        QString folder = src.themesDir + "/" + g;
        if (g.startsWith(QStringLiteral("packages/")) && !src.packagesRoot.isEmpty() && QFileInfo(src.packagesRoot + "/" + g).isDir())
            folder = src.packagesRoot + "/" + g;           // S3g
        for (const QString &sub : kArtFolders) {
            const QDir dir(folder + "/" + sub);
            if (!dir.exists())
                continue;
            for (const QFileInfo &fi : dir.entryInfoList(QDir::Files, QDir::Name)) {
                if (!kArtSuffixes.contains(fi.suffix().toLower()))
                    continue;
                QFile f(fi.absoluteFilePath());
                if (f.open(QIODevice::ReadOnly))
                    d.files.insert("art/" + sub + "/" + fi.fileName(), f.readAll());
            }
        }
    }

    const QString now = QDateTime::currentDateTime().toString(Qt::ISODate);
    d.manifest = QJsonObject{
        { "format_version", kFormatVersion },
        { "id", slug(key) },
        { "name", v1.value("name").toString(key) },
        { "author", author },
        { "created", now },
        { "modified", now },
        { "designed_for", profile.value("id").toString() },
        { "checked_profiles", QJsonArray() },
        { "vehicle", vehicleId },
        { "theme_mode", QStringLiteral("head_unit") },
        { "min_headunit_version", headUnitVersion() },
        { "converted_from", QString("layouts/" + key + ".json") },
    };
    updateSizes(&d, profile);
    return d;
}

QString themeMode(const ThemeDoc &doc)
{
    return doc.manifest.value("theme_mode").toString() == QLatin1String("cluster") ? QStringLiteral("cluster")
                                                                                    : QStringLiteral("head_unit");
}

QStringList clusterMissing(const ThemeDoc &doc)
{
    bool speed = false, fuel = false, lamps = false;
    for (const QJsonValue &v : doc.layout.value("items").toArray()) {
        const QJsonObject it = v.toObject();
        const QString type = it.value("type").toString();
        if (type == QLatin1String("speed"))
            speed = true;
        else if (type == QLatin1String("fuel"))
            fuel = true;
        else if (type == QLatin1String("lamps")) {
            const QString g = doc.widgets.value(it.value("id").toString()).value("cluster").toObject().value("group").toString("all");
            if (g == QLatin1String("all") || g == QLatin1String("warn"))
                lamps = true;
        }
    }
    QStringList m;
    if (!speed)
        m << QStringLiteral("a speed gauge");
    if (!fuel)
        m << QStringLiteral("a fuel gauge");
    if (!lamps)
        m << QStringLiteral("warning lamps (All lamps or Warning lamps)");
    return m;
}

QVariantList standardsIssues(const ThemeDoc &doc)
{
    QVariantList out;
    auto note = [&out](const char *level, const QString &check, const QString &text, const QString &item = QString()) {
        out << QVariantMap{ { "level", QString::fromLatin1(level) }, { "check", check }, { "text", text }, { "item", item } };
    };
    const bool cluster = themeMode(doc) == QLatin1String("cluster");

    // required items (Cluster mode only; optional in Head unit mode)
    const QString req = QStringLiteral("Required items");
    if (cluster) {
        const QStringList miss = clusterMissing(doc);
        for (const QString &m : miss)
            note("block", req, QStringLiteral("Cluster mode needs %1").arg(m));
        if (miss.isEmpty())
            note("pass", req, QStringLiteral("Speed, fuel and warning lamps are all there"));
    } else {
        note("pass", req, QStringLiteral("Head unit mode: speed, fuel and warning lamps are optional"));
    }

    // items in drawing order: later = in front (higher z, then later in the list)
    struct It { QString id, type; double x, y, w, h, z; int n; };
    QList<It> items;
    int n = 0;
    for (const QJsonValue &v : doc.layout.value("items").toArray()) {
        const QJsonObject o = v.toObject();
        items << It{ o.value("id").toString(), o.value("type").toString(), o.value("x").toDouble(), o.value("y").toDouble(),
                     o.value("w").toDouble(), o.value("h").toDouble(), o.value("z").toDouble(), n++ };
    }
    auto inFront = [](const It &a, const It &b) { return a.z > b.z || (qFuzzyCompare(a.z + 1, b.z + 1) && a.n > b.n); };
    auto overlap = [](const It &a, const It &b) {
        const double w = qMin(a.x + a.w, b.x + b.w) - qMax(a.x, b.x), h = qMin(a.y + a.h, b.y + b.h) - qMax(a.y, b.y);
        return (w > 0 && h > 0) ? (w * h) / qMax(1e-9, a.w * a.h) : 0.0;     // share of a that is covered
    };
    auto label = [](const QString &t) {
        static const QHash<QString, QString> names{ { "speed", "speed gauge" }, { "rpm", "rev counter" }, { "lamps", "warning lamps" },
                                                    { "carplay", "app window" }, { "zcar", "Model" }, { "fuel", "fuel gauge" } };
        return names.value(t, t);
    };

    // warning lamps: fixed ISO 2575 set, never covered (both modes: spec "Tell-tale rules")
    const QString lampsCheck = QStringLiteral("Warning lamps");
    bool anyLamps = false;
    for (const It &a : std::as_const(items)) {
        if (a.type != QLatin1String("lamps"))
            continue;
        anyLamps = true;
        bool covered = false;
        for (const It &b : std::as_const(items))
            if (b.id != a.id && inFront(b, a) && overlap(a, b) > 0.02) {
                note("block", lampsCheck, QStringLiteral("Warning lamps are covered by the %1 in front of them").arg(label(b.type)), a.id);
                covered = true;
            }
        if (!covered)
            note("pass", lampsCheck, QStringLiteral("Warning lamps are not covered; their symbols and colours are the fixed ISO 2575 set"), a.id);
    }
    if (!anyLamps)
        note("pass", lampsCheck, QStringLiteral("No warning lamps in this theme"));

    // speed always visible (block in Cluster mode, warning in Head unit mode)
    const QString visCheck = QStringLiteral("Always visible");
    for (const It &a : std::as_const(items)) {
        if (a.type != QLatin1String("speed"))
            continue;
        bool covered = false;
        for (const It &b : std::as_const(items))
            if (b.id != a.id && inFront(b, a) && overlap(a, b) > 0.02) {
                note(cluster ? "block" : "warn", visCheck, QStringLiteral("The speed gauge is partly covered by the %1 in front of it").arg(label(b.type)), a.id);
                covered = true;
            }
        if (!covered)
            note("pass", visCheck, QStringLiteral("The speed gauge is not covered"), a.id);
    }

    // a value shown twice: both copies are measured by the size and contrast checks
    QHash<QString, int> count;
    for (const It &a : std::as_const(items))
        if (a.type == QLatin1String("speed") || a.type == QLatin1String("rpm") || a.type == QLatin1String("fuel"))
            count[a.type]++;
    for (auto it = count.cbegin(); it != count.cend(); ++it)
        if (it.value() > 1)
            note("pass", QStringLiteral("Both copies legible"),
                 QStringLiteral("The %1 is shown %2 times: every copy is held to the size and contrast checks").arg(label(it.key())).arg(it.value()));
    return out;
}

ThemeDoc newBlank(const QString &name, const QVariantMap &profile, const QString &vehicleId, const QJsonObject &dayBlock)
{
    ThemeDoc d;
    QJsonObject L;
    L.insert("frame", QStringLiteral("stage"));
    L.insert("stage", QStringLiteral("free"));
    L.insert("wing_fraction", 0.30);
    L.insert("items", QJsonArray());
    d.layout = L;
    d.palettes = QJsonObject{ { "day", dayBlock }, { "night", derivedNight(dayBlock) } };
    const QString now = QDateTime::currentDateTime().toString(Qt::ISODate);
    d.manifest = QJsonObject{
        { "format_version", kFormatVersion },
        { "id", slug(name) },
        { "name", name },
        { "author", QString() },
        { "created", now },
        { "modified", now },
        { "designed_for", profile.value("id").toString() },
        { "checked_profiles", QJsonArray() },
        { "vehicle", vehicleId },
        { "theme_mode", QStringLiteral("head_unit") },
        { "min_headunit_version", headUnitVersion() },
    };
    updateSizes(&d, profile);
    return d;
}

ThemeDoc viewFor(const ThemeDoc &doc, bool nightView)
{
    if (!nightView)
        return doc;
    ThemeDoc v = doc;
    QJsonObject day = doc.palettes.value("day").toObject();
    const QJsonObject night = doc.palettes.value("night").toObject();
    if (night.value("colours").isObject())
        day.insert("colours", night.value("colours"));      // night colours on the day's look and pictures
    QJsonObject p = v.palettes;
    p.insert("day", day);
    v.palettes = p;
    return v;
}

ThemeDoc mergeLegacy(const ThemeDoc &base, const QJsonObject &v1, const LegacySources &src, const QVariantMap &profile,
                     bool nightView)
{
    // what the editor made, read the same way an old theme is converted
    const ThemeDoc tmp = fromLegacy(v1, base.id().isEmpty() ? QStringLiteral("theme") : base.id(), src, profile,
                                    base.manifest.value("vehicle").toString(), QString());
    ThemeDoc next = base;

    // layout: geometry from the canvas, unknown top-level fields and per-item reflow priority from the package
    QHash<QString, QJsonObject> oldItems;
    for (const QJsonValue &v : base.layout.value("items").toArray())
        oldItems.insert(v.toObject().value("id").toString(), v.toObject());
    QJsonObject L = base.layout;
    for (auto it = tmp.layout.constBegin(); it != tmp.layout.constEnd(); ++it)
        L.insert(it.key(), it.value());
    QJsonArray items;
    for (const QJsonValue &v : tmp.layout.value("items").toArray()) {
        QJsonObject it = v.toObject();
        const QJsonObject old = oldItems.value(it.value("id").toString());
        if (old.contains("priority"))
            it.insert("priority", old.value("priority"));
        items.append(it);
    }
    L.insert("items", items);
    next.layout = L;

    // item looks: what the head unit knows comes from the canvas, anything else the package had is kept
    static const QStringList known{ "style", "bare", "shape", "shapeadj", "align", "palette", "cluster", "txt", "lim",
                                    "cols", "textfit", "wrap", "clip", "fade", "fx" };
    // (items still in the old grid regions carry only their style in the editor, so their other looks are kept)
    QSet<QString> freeIds;
    for (const QJsonValue &v : tmp.layout.value("items").toArray())
        if (v.toObject().value("region").toString() == QLatin1String("free"))
            freeIds.insert(v.toObject().value("id").toString());
    next.widgets.clear();
    for (auto it = tmp.widgets.constBegin(); it != tmp.widgets.constEnd(); ++it) {
        QJsonObject w = base.widgets.value(it.key());
        if (freeIds.contains(it.key()))
            for (const QString &k : known)
                w.remove(k);                        // a look switched off in the editor is gone from the package too
        for (auto f = it.value().constBegin(); f != it.value().constEnd(); ++f)
            w.insert(f.key(), f.value());
        next.widgets.insert(it.key(), w);
    }

    // colours
    const QJsonObject baseDay = base.palettes.value("day").toObject();
    QJsonObject baseNight = base.palettes.value("night").toObject();
    QJsonObject canvas = v1.value("theme").toObject();
    canvas.remove("night_colours");
    const QString g = canvas.value("graphics").toString();
    const bool ownArt = g.startsWith(QLatin1String("packages/"));      // the package's own pictures, as installed on the canvas
    if (ownArt) {
        if (baseDay.contains("graphics"))
            canvas.insert("graphics", baseDay.value("graphics"));
        else
            canvas.remove("graphics");
    } else if (!g.isEmpty() && g != baseDay.value("graphics").toString()) {
        // another colour set brought its own pictures: they replace the package's
        for (auto it = next.files.begin(); it != next.files.end();) {
            if (it.key().startsWith(QLatin1String("art/")))
                it = next.files.erase(it);
            else
                ++it;
        }
        for (auto it = tmp.files.constBegin(); it != tmp.files.constEnd(); ++it)
            if (it.key().startsWith(QLatin1String("art/")))
                next.files.insert(it.key(), it.value());
    }

    QJsonObject day = baseDay, night = baseNight;
    if (nightView) {
        // the canvas showed night: only its colours belong to the night palette
        if (canvas.value("colours").toObject() != baseNight.value("colours").toObject()) {
            night.insert("colours", canvas.value("colours"));
            night.remove("derived");
            night.remove("source");
        }
    } else {
        day = canvas;
        const QString twin = day.value("look").toObject().value("night_theme").toString();
        const QString oldTwin = baseDay.value("look").toObject().value("night_theme").toString();
        const bool fromTwin = night.value("source").toString().startsWith(QLatin1String("night_theme"));
        if (night.contains("derived") || (fromTwin && twin != oldTwin)) {
            // a night look that was worked out from the day (not drawn by hand) follows the day
            night = QJsonObject();
            if (!twin.isEmpty() && src.presetBlock) {
                night = src.presetBlock(twin);
                night.insert("source", QString("night_theme " + twin));
            }
            if (night.isEmpty())
                night = derivedNight(day);
        }
    }
    QJsonObject P = base.palettes;
    P.insert("day", day);
    P.insert("night", night);
    next.palettes = P;
    return next;
}

QJsonObject toLegacy(const ThemeDoc &doc, const QString &graphicsKey)
{
    const bool free = doc.layout.value("stage").toString() == "free";
    QJsonArray ws;
    for (const QJsonValue &v : doc.layout.value("items").toArray()) {
        const QJsonObject it = v.toObject();
        const QString id = it.value("id").toString();
        QJsonObject w = doc.widgets.value(id);
        w.insert("id", id);
        w.insert("type", it.value("type").toString());
        const QString region = it.value("region").toString(free ? "free" : "right");
        w.insert("region", region);
        w.insert("weight", it.value("weight").toDouble(1.0));
        if (region == "free") {
            w.insert("x", it.value("x").toDouble());
            w.insert("y", it.value("y").toDouble());
            w.insert("w", it.value("w").toDouble());
            w.insert("h", it.value("h").toDouble());
            w.insert("z", it.value("z").toInt());
        }
        ws.append(w);
    }
    QJsonObject theme = doc.palettes.value("day").toObject();
    if (!graphicsKey.isEmpty())
        theme.insert("graphics", graphicsKey);
    // S2: the package's own night palette; the Head Unit uses it at night instead of the old night rules
    const QJsonObject nightCols = doc.palettes.value("night").toObject().value("colours").toObject();
    if (!nightCols.isEmpty())
        theme.insert("night_colours", nightCols);
    else
        theme.remove("night_colours");
    QJsonObject o;
    o.insert("name", doc.name());
    o.insert("version", 1);
    o.insert("stage", free ? QStringLiteral("free") : QStringLiteral("grid"));
    o.insert("wing_fraction", doc.layout.value("wing_fraction").toDouble(0.30));
    o.insert("widgets", ws);
    if (doc.layout.value("canvas_mm").isArray())           // the shape of the screen it was made for (screenfit.h)
        o.insert("canvas_mm", doc.layout.value("canvas_mm"));
    o.insert("theme", theme);
    // S3e: the car the theme was made for, so the head unit's gauges use its ranges
    const QJsonObject car = doc.manifest.value("vehicle_profile").toObject();
    if (!car.isEmpty())
        o.insert("car", car);
    o.insert("package", QJsonObject{ { "id", doc.id() },
                                     { "format_version", doc.manifest.value("format_version").toInt() },
                                     { "designed_for", doc.manifest.value("designed_for").toString() } });
    return o;
}

// ---- the theme's 3D scene items ----
static QStringList usedModels(const ThemeDoc &doc)          // "kind/id" of every scene item a Model widget uses
{
    static const QRegularExpression rx(QStringLiteral("^zc_(model|ground|edging|prop1|prop2|fx1|fx2)(-[2-5])?$"));
    QStringList out;
    QList<QJsonObject> clusters;                  // an item's settings live in widgets/<id>.json (older files: in the item)
    for (const QJsonValue &it : doc.layout.value("items").toArray())
        clusters << it.toObject().value("cluster").toObject();
    for (auto w = doc.widgets.cbegin(); w != doc.widgets.cend(); ++w)
        clusters << w.value().value("cluster").toObject();
    for (const QJsonObject &cl : clusters) {
        for (auto c = cl.constBegin(); c != cl.constEnd(); ++c) {
            const QRegularExpressionMatch m = rx.match(c.key());
            QString id = c.value().toString();
            if (id.startsWith(QLatin1String("folder:")))       // the lists' ids are "folder:<folder name>"
                id = id.mid(7);
            if (!m.hasMatch() || id.isEmpty() || id.contains('/') || id.contains(".."))
                continue;
            QString kind = m.captured(1);
            if (kind.startsWith("prop")) kind = "prop";
            else if (kind.startsWith("fx")) kind = "fx";
            if (!out.contains(kind + "/" + id))
                out << kind + "/" + id;
        }
    }
    // a Model widget from before December 2026 that names no car means the Z4, which no longer comes with FDC2: carried too
    for (const QJsonValue &it : doc.layout.value("items").toArray()) {
        const QJsonObject o = it.toObject();
        if (o.value("type").toString() != QLatin1String("zcar"))
            continue;
        const QString m = doc.widgets.value(o.value("id").toString()).value("cluster").toObject().value("zc_model").toString(o.value("cluster").toObject().value("zc_model").toString());
        if ((m.isEmpty() || m == QLatin1String("wire") || m == QLatin1String("solid")) && !out.contains(QStringLiteral("model/z4_e85_solid")))
            out << QStringLiteral("model/z4_e85_solid");
    }
    return out;
}

void addModels(ThemeDoc *doc, const QString &modelsDir)
{
    if (!doc || modelsDir.isEmpty())
        return;
    const QStringList used = usedModels(*doc);
    // what it carried before goes, to be put in fresh; one that is used but not in this library (a theme from someone
    // else) keeps the copy the theme brought
    for (auto it = doc->files.begin(); it != doc->files.end(); ) {
        const QString km = it.key().section('/', 1, 2);
        const bool stale = it.key().startsWith(QLatin1String("models/"))
                           && (!used.contains(km) || QFileInfo::exists(modelsDir + "/" + km + "/model.json"));
        it = stale ? doc->files.erase(it) : std::next(it);
    }
    for (const QString &km : used) {
        const QDir dir(modelsDir + "/" + km);
        if (!dir.exists())
            continue;
        for (const QFileInfo &fi : dir.entryInfoList(QDir::Files, QDir::Name)) {
            // only what draws it (model.json, behaviour, parts, pictures): the .glb / .blend it was made from stays here
            if (fi.fileName().startsWith('.') || QStringList{ "glb", "gltf", "blend", "txt", "md" }.contains(fi.suffix().toLower()))
                continue;
            QFile f(fi.absoluteFilePath());
            if (f.open(QIODevice::ReadOnly))
                doc->files.insert("models/" + km + "/" + fi.fileName(), f.readAll());
        }
    }
}

int installModels(const ThemeDoc &doc, const QString &modelsDir)
{
    int added = 0;
    QStringList done, skip;
    for (auto it = doc.files.cbegin(); it != doc.files.cend(); ++it) {
        const QString n = it.key();
        if (!n.startsWith(QLatin1String("models/")) || n.count('/') != 3 || n.contains(".."))
            continue;
        const QString km = n.section('/', 1, 2), file = n.section('/', 3);
        if (skip.contains(km))
            continue;
        const QString dir = modelsDir + "/" + km;
        if (!done.contains(km)) {
            if (QFileInfo::exists(dir + "/model.json")) { skip << km; continue; }     // already there: leave it
            QDir().mkpath(dir);
            done << km;
            ++added;
        }
        QFile f(dir + "/" + file);
        if (f.open(QIODevice::WriteOnly))
            f.write(it.value());
    }
    return added;
}

// ---- the code widgets a theme uses ----
void addCode(ThemeDoc *doc, const QString &codeDir)
{
    QStringList used;
    for (auto w = doc->widgets.cbegin(); w != doc->widgets.cend(); ++w) {
        const QString id = w.value().value("cluster").toObject().value("wid").toString();
        if (CodeWidgets::goodId(id) && !used.contains(id))
            used << id;
    }
    for (auto it = doc->files.begin(); it != doc->files.end(); ) {     // fresh copies, but one this PC does not have keeps what the theme brought
        const QString id = it.key().section('/', 1, 1);
        const bool stale = it.key().startsWith(QLatin1String("code/")) && (!used.contains(id) || QFileInfo::exists(codeDir + "/" + id + "/Widget.qml"));
        it = stale ? doc->files.erase(it) : std::next(it);
    }
    for (const QString &id : used)
        for (const QFileInfo &fi : QDir(codeDir + "/" + id).entryInfoList(QDir::Files, QDir::Name)) {
            QFile f(fi.absoluteFilePath());
            if (!fi.fileName().startsWith('.') && f.open(QIODevice::ReadOnly))
                doc->files.insert("code/" + id + "/" + fi.fileName(), f.readAll());
        }
}

int installCode(const ThemeDoc &doc, const QString &codeDir, bool overwrite, bool mark)
{
    static const QRegularExpression okFile(QStringLiteral("^[A-Za-z0-9][A-Za-z0-9 _.()-]*$"));
    QStringList done, skip;
    for (auto it = doc.files.cbegin(); it != doc.files.cend(); ++it) {
        const QString n = it.key(), id = n.section('/', 1, 1), file = n.section('/', 2);
        if (!n.startsWith(QLatin1String("code/")) || n.count('/') != 2 || !CodeWidgets::goodId(id) || !okFile.match(file).hasMatch() || skip.contains(id))
            continue;
        const QString dir = codeDir + "/" + id;
        if (!done.contains(id)) {
            if (QFileInfo::exists(dir + "/Widget.qml") && !overwrite) { skip << id; continue; }
            QDir(dir).removeRecursively();
            QDir().mkpath(dir);
            done << id;
        }
        QFile f(dir + "/" + file);
        if (f.open(QIODevice::WriteOnly))
            f.write(it.value());
    }
    if (mark && !done.isEmpty())
        CodeWidgets::setBrought(codeDir, done, true);
    return int(done.size());
}

bool install(const ThemeDoc &doc, const QString &key, const QString &layoutsDir, const QString &themesDir /* S3g: the packages root */, QString *error,
             bool allowEmpty)
{
    const QStringList p = problems(doc, allowEmpty);
    if (!p.isEmpty()) {
        if (error)
            *error = p.first();
        return false;
    }
    QString graphicsKey;
    bool hasArt = false;
    for (auto it = doc.files.cbegin(); it != doc.files.cend(); ++it)
        if (it.key().startsWith("art/"))
            hasArt = true;
    if (hasArt) {
        const QString dir = themesDir + "/packages/" + key;
        QDir(dir).removeRecursively();                 // only this package's own copy of its pictures
        for (auto it = doc.files.cbegin(); it != doc.files.cend(); ++it) {
            const QString n = it.key();
            if (!n.startsWith("art/"))
                continue;
            const QString rel = n.mid(4);
            if (!kArtFolders.contains(rel.section('/', 0, 0)) || rel.count('/') != 1)
                continue;                              // only art/dials, art/needles, art/info are used
            const QString path = dir + "/" + rel;
            QDir().mkpath(QFileInfo(path).absolutePath());
            QFile f(path);
            if (!f.open(QIODevice::WriteOnly) || f.write(it.value()) != it.value().size()) {
                if (error)
                    *error = QStringLiteral("cannot write ") + path;
                return false;
            }
        }
        // a theme.json makes the folder visible to the theme loader (colours come from the layout file)
        QFile tj(dir + "/theme.json");
        if (tj.open(QIODevice::WriteOnly))
            tj.write(pretty(QJsonObject{ { "name", doc.name() }, { "package", key } }));
        graphicsKey = "packages/" + key;
    }
    QDir().mkpath(layoutsDir);
    QSaveFile f(layoutsDir + "/" + key + ".json");
    if (!f.open(QIODevice::WriteOnly)) {
        if (error)
            *error = QStringLiteral("cannot write ") + layoutsDir;
        return false;
    }
    f.write(QJsonDocument(toLegacy(doc, graphicsKey)).toJson());
    if (!f.commit()) {
        if (error)
            *error = QStringLiteral("cannot save the theme in ") + layoutsDir;
        return false;
    }
    return true;
}

} // namespace ThemePackage
