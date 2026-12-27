// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "studiochecks.h"

#include <QColor>
#include <QDateTime>
#include <QFontMetricsF>
#include <QHash>
#include <QImage>
#include <QJSValue>
#include <QQuickItem>
#include <QRegularExpression>
#include <QtMath>
#include <algorithm>
#include <cstring>

#include "studiobackend.h"

namespace {
// ---- the numbers (spec "Automotive UI/UX standards"; ISO 15008 levels as public summaries give them) ----
constexpr double kRecommendedArcMin = 20;   // speed, rpm, warnings, menu labels
constexpr double kAcceptableArcMin = 16;    // secondary labels
constexpr double kMinimumArcMin = 12;       // nothing below this
constexpr double kDefaultViewingMm = 750;   // the FDC2 centre screen until measured
constexpr double kContrastDay = 4.5;        // text, day palette (ISO minimum 3:1; Android for Cars 4.5:1)
constexpr double kContrastNight = 5.0;      // text, night palette
constexpr double kTouchMm = 12;             // touch target (76 dp, Android for Cars)
constexpr double kGlareShare = 0.12;        // night: share of the screen that may be bright (project working value)
constexpr double kBrightLum = 0.5;          // "bright" = relative luminance over this

double channel(double c) { c /= 255.0; return c <= 0.04045 ? c / 12.92 : qPow((c + 0.055) / 1.055, 2.4); }
double lum(QRgb p) { return 0.2126 * channel(qRed(p)) + 0.7152 * channel(qGreen(p)) + 0.0722 * channel(qBlue(p)); }
double ratio(double a, double b) { return (qMax(a, b) + 0.05) / (qMin(a, b) + 0.05); }

QVariantMap issue(const char *level, const QString &check, const QString &text, const QString &item = QString())
{
    return QVariantMap{ { "level", QString::fromLatin1(level) }, { "check", check }, { "text", text }, { "item", item } };
}

QVariantMap toMap(const QVariant &v)
{
    if (v.userType() == qMetaTypeId<QJSValue>())
        return v.value<QJSValue>().toVariant().toMap();
    return v.toMap();
}

QString itemName(const QString &type)
{
    static const QHash<QString, QString> n{
        { "speed", "Speed gauge" }, { "rpm", "Rev counter" }, { "fuel", "Fuel gauge" }, { "coolant", "Coolant gauge" },
        { "oil", "Oil temperature gauge" }, { "volt", "Voltage gauge" }, { "throttle", "Throttle gauge" }, { "lamps", "Warning lamps" },
        { "clock", "Clock" }, { "obc", "Trip computer" }, { "gear", "Gear indicator" }, { "laptimer", "Lap timer" },
        { "zcar", "Model" }, { "roof", "Roof" }, { "controls", "Controls" }, { "volume", "Volume" }, { "music", "Music player" }, { "gforce", "G-force" },
        { "boost", "Boost gauge" }, { "shape", "Shape" }, { "camera", "Camera" } };
    return n.value(type, type.isEmpty() ? QStringLiteral("Screen") : type.left(1).toUpper() + type.mid(1));
}

struct Owner { QString type, id; bool menu = false; bool symbol = false; };

// the widget (WidgetHost: has cfg and isGauge) a piece of the screen belongs to, and whether it is in the side menu
Owner ownerOf(QQuickItem *it, QQuickItem *root)
{
    Owner o;
    bool found = false;
    for (QQuickItem *p = it->parentItem(); p && p != root; p = p->parentItem()) {
        const char *cn = p->metaObject()->className();
        if (std::strstr(cn, "SideMenu"))
            o.menu = true;
        if (std::strstr(cn, "TellTales"))
            o.symbol = true;                        // characters drawn inside a lamp symbol (ISO 15008 leaves them out)
        if (!found && p->metaObject()->indexOfProperty("isGauge") >= 0 && p->metaObject()->indexOfProperty("cfg") >= 0) {
            const QVariantMap cfg = toMap(p->property("cfg"));
            o.type = cfg.value("type").toString();
            o.id = cfg.value("id").toString();
            found = true;
        }
    }
    return o;
}

// the font size a Text really draws with (Fit text shrinks below font.pixelSize)
double drawnPixelSize(QQuickItem *t, QFont *font)
{
    *font = t->property("font").value<QFont>();
    const QVariant fi = t->property("fontInfo");                // Qt 6.3+
    if (fi.isValid()) {
        double px = 0;
        if (fi.userType() == qMetaTypeId<QJSValue>()) px = fi.value<QJSValue>().property("pixelSize").toNumber();
        else px = fi.toMap().value("pixelSize").toDouble();
        if (px > 0)
            return px;
    }
    const int lines = qMax(1, t->property("lineCount").toInt());
    const double ph = t->property("paintedHeight").toDouble();
    if (ph > 0)
        return ph / lines / 1.2;
    return font->pixelSize() > 0 ? font->pixelSize() : font->pointSizeF() * 96 / 72;
}

struct Walk {
    QQuickItem *root;
    QList<QPair<QQuickItem *, double>> texts, symbols, mouse;   // item, effective opacity
};

void walk(QQuickItem *it, double opacity, Walk &w)
{
    if (!it->isVisible())
        return;
    const double op = opacity * it->opacity();
    if (op < 0.05)
        return;
    if (it->inherits("QQuickText"))
        w.texts << qMakePair(it, op);
    else if (it->inherits("QQuickMouseArea") && it->isEnabled())
        w.mouse << qMakePair(it, op);
    if (std::strstr(it->metaObject()->className(), "TellTales") && it->metaObject()->indexOfProperty("s") >= 0)
        w.symbols << qMakePair(it, op);
    const auto kids = it->childItems();
    for (QQuickItem *c : kids)
        walk(c, op, w);
}
} // namespace

StudioChecks::StudioChecks(StudioBackend &studio, QObject *parent) : QObject(parent), m_studio(studio)
{
    // "fresh" follows every edit (a flag: comparing the whole theme on every edit was slow; Export still compares)
    connect(&m_studio, &StudioBackend::docChanged, this, [this] { if (!m_stale) { m_stale = true; emit changed(); } });
}

double StudioChecks::capMm(double arcMinutes, double viewingMm)
{
    return viewingMm * qTan(qDegreesToRadians(arcMinutes / 60.0));
}

QVariantMap StudioChecks::limits() const
{
    return QVariantMap{ { "recommendedMm", capMm(kRecommendedArcMin, kDefaultViewingMm) },
                        { "acceptableMm", capMm(kAcceptableArcMin, kDefaultViewingMm) },
                        { "minimumMm", capMm(kMinimumArcMin, kDefaultViewingMm) },
                        { "viewingMm", kDefaultViewingMm }, { "contrastDay", kContrastDay }, { "contrastNight", kContrastNight },
                        { "touchMm", kTouchMm }, { "glarePercent", kGlareShare * 100 } };
}

int StudioChecks::blocks() const
{
    int n = 0;
    for (const QVariant &v : m_results) n += v.toMap().value("level") == QLatin1String("block");
    return n;
}

int StudioChecks::warns() const
{
    int n = 0;
    for (const QVariant &v : m_results) n += v.toMap().value("level") == QLatin1String("warn");
    return n;
}

bool StudioChecks::fresh() const { return m_hasRun && !m_stale; }

void StudioChecks::begin() { m_rendered.clear(); }

void StudioChecks::measure(QQuickItem *screen, const QVariant &image, bool night, double pxPerMm, double viewingMm)
{
    if (!screen || pxPerMm <= 0)
        return;
    if (viewingMm <= 0)
        viewingMm = kDefaultViewingMm;
    const QImage img = image.value<QImage>().convertToFormat(QImage::Format_ARGB32);
    const bool haveImg = !img.isNull() && screen->width() > 0;
    const double kx = haveImg ? img.width() / screen->width() : 1, ky = haveImg ? img.height() / screen->height() : 1;
    const QString view = night ? QStringLiteral("night") : QStringLiteral("day");
    const double recMm = capMm(kRecommendedArcMin, viewingMm), accMm = capMm(kAcceptableArcMin, viewingMm),
                 minMm = capMm(kMinimumArcMin, viewingMm);
    const double needContrast = night ? kContrastNight : kContrastDay;

    Walk w{ screen, {}, {}, {} };
    walk(screen, 1.0, w);
    static const QRegularExpression numeric(QStringLiteral("^[\\d\\s.,:+\\-]*\\d[\\d\\s.,:+\\-]*$"));
    static const QRegularExpression units(QStringLiteral("^(mph|km/?h|rpm|x\\s*1000|×\\s*1000|°\\s*[cf]|%|v|l|bar|psi|gear.*|\\(estimated\\))$"),
                                          QRegularExpression::CaseInsensitiveOption);

    // worst case per item: { key -> (score, text) }; score = measured / needed (lower is worse)
    struct Worst { double score = 1e9; QString text; const char *level = "pass"; QString item; };
    QHash<QString, Worst> sizeW, contW;
    int measured = 0;

    for (const auto &pr : std::as_const(w.texts)) {
        QQuickItem *t = pr.first;
        const QString s = t->property("text").toString().trimmed();
        if (s.isEmpty() || t->width() < 1 || t->height() < 1)
            continue;
        const Owner o = ownerOf(t, screen);
        if (o.symbol || o.type == QLatin1String("carplay") || o.type == QLatin1String("camera") || (o.type.isEmpty() && !o.menu))
            continue;                               // phone picture, lamp symbol letters, screen notices: not theme text
        const QRectF mr = t->mapRectToItem(screen, QRectF(0, 0, t->width(), t->height()));
        const QRectF vis = mr.intersected(QRectF(0, 0, screen->width(), screen->height()));
        if (vis.width() < 1 || vis.height() < 1)
            continue;
        ++measured;
        const QString key = o.menu ? QStringLiteral("menu") : o.id;
        const QString who = o.menu ? QStringLiteral("Menu") : itemName(o.type);
        const QString quoted = s.length() > 18 ? s.left(16) + QStringLiteral("...") : s;

        // ---- size: cap height where it lands, in mm ----
        if (!night) {                               // size does not change with the palette: measured once
            QFont f;
            const double px = drawnPixelSize(t, &f);
            f.setPixelSize(qMax(1, qRound(px)));
            const double cap = QFontMetricsF(f).capHeight() * qAbs(mr.height() / t->height());
            const double mm = cap / pxPerMm;
            const bool isNum = numeric.match(s).hasMatch();
            const bool isUnit = units.match(s).hasMatch();
            const bool critical = o.menu || ((o.type == QLatin1String("speed") || o.type == QLatin1String("rpm")) && isNum);
            double need = minMm;
            const char *level = "block";
            QString levelName = QStringLiteral("the minimum");
            if (critical) { need = recMm; levelName = QStringLiteral("the recommended size"); }
            else if (!isUnit && mm >= minMm) { need = accMm; level = "warn"; levelName = QStringLiteral("the acceptable size"); }
            const double score = mm / need;
            Worst &wz = sizeW[key];
            if (score < wz.score) {
                wz.score = score;
                wz.item = o.menu ? QString() : o.id;
                wz.level = score < 1 ? level : "pass";
                wz.text = score < 1
                    ? QStringLiteral("%1: \"%2\" is %3 mm high, under %4 (%5 mm at %6 mm viewing distance)")
                          .arg(who, quoted).arg(mm, 0, 'f', 1).arg(levelName).arg(need, 0, 'f', 1).arg(int(viewingMm))
                    : QStringLiteral("%1: smallest text %2 mm high, large enough").arg(who).arg(mm, 0, 'f', 1);
            }
        }

        // ---- contrast against the pixels really behind it ----
        if (haveImg) {
            const QColor c = t->property("color").value<QColor>();
            const QRgb fg = c.rgb();
            const QRect pr2 = QRect(int(vis.x() * kx), int(vis.y() * ky), qMax(1, int(vis.width() * kx)), qMax(1, int(vis.height() * ky)))
                                  .intersected(img.rect());
            const int step = qMax(1, int(qSqrt(double(pr2.width()) * pr2.height() / 3000.0)));
            QList<QRgb> bg, all;
            for (int y = pr2.top(); y <= pr2.bottom(); y += step) {
                const QRgb *line = reinterpret_cast<const QRgb *>(img.constScanLine(y));
                for (int x = pr2.left(); x <= pr2.right(); x += step) {
                    const QRgb p = line[x];
                    all << p;
                    if (qAbs(qRed(p) - qRed(fg)) + qAbs(qGreen(p) - qGreen(fg)) + qAbs(qBlue(p) - qBlue(fg)) > 80)
                        bg << p;
                }
            }
            QList<QRgb> &use = bg.size() >= qMax(4, all.size() / 5) ? bg : all;
            if (!use.isEmpty()) {
                std::sort(use.begin(), use.end(), [](QRgb a, QRgb b) { return lum(a) < lum(b); });
                const QRgb back = use.at(use.size() / 2);
                const double a = qBound(0.0, c.alphaF() * pr.second, 1.0);
                const QRgb eff = qRgb(int(qRed(fg) * a + qRed(back) * (1 - a)), int(qGreen(fg) * a + qGreen(back) * (1 - a)),
                                      int(qBlue(fg) * a + qBlue(back) * (1 - a)));
                const double r = ratio(lum(eff), lum(back));
                const double score = r / needContrast;
                Worst &wc = contW[key];
                if (score < wc.score) {
                    wc.score = score;
                    wc.item = o.menu ? QString() : o.id;
                    wc.level = score < 1 ? "block" : "pass";
                    wc.text = score < 1
                        ? QStringLiteral("%1 (%2): \"%3\" has a contrast of %4:1 against what is behind it, under %5:1")
                              .arg(who, view, quoted).arg(r, 0, 'f', 1).arg(needContrast, 0, 'f', 1)
                        : QStringLiteral("%1 (%2): lowest contrast %3:1, fine").arg(who, view).arg(r, 0, 'f', 1);
                }
            }
        }
    }
    for (auto it = sizeW.cbegin(); it != sizeW.cend(); ++it)
        m_rendered << issue(it->level, QStringLiteral("Text size"), it->text, it->item);
    for (auto it = contW.cbegin(); it != contW.cend(); ++it)
        m_rendered << issue(it->level, night ? QStringLiteral("Contrast at night") : QStringLiteral("Contrast by day"), it->text, it->item);
    if (measured == 0 && !night)
        m_rendered << issue("pass", QStringLiteral("Text size"), QStringLiteral("No text on the screen to measure"));

    // ---- warning lamp symbols: the same size check as text (recommended level) ----
    if (!night) {
        for (const auto &pr : std::as_const(w.symbols)) {
            QQuickItem *t = pr.first;
            const Owner o = ownerOf(t, screen);
            const double sc = t->height() > 0 ? qAbs(t->mapRectToItem(screen, QRectF(0, 0, t->width(), t->height())).height() / t->height()) : 1;
            const double mm = t->property("s").toDouble() * sc / pxPerMm;
            m_rendered << (mm < recMm
                ? issue("block", QStringLiteral("Lamp size"),
                        QStringLiteral("Warning lamp symbols are %1 mm, under the recommended %2 mm: make the lamps item bigger")
                            .arg(mm, 0, 'f', 1).arg(recMm, 0, 'f', 1), o.id)
                : issue("pass", QStringLiteral("Lamp size"), QStringLiteral("Warning lamp symbols are %1 mm, large enough").arg(mm, 0, 'f', 1), o.id));
        }
    }

    // ---- plugin trial: warning lamps against what is behind them (ISO 2575 4.6: symbols shall contrast well
    //      with their background). The lamp colours are fixed, so this checks the theme around them. 3:1 is the
    //      project's working level for symbols (the usual non-text minimum); ISO 2575 gives no number.
    if (haveImg) {
        for (const auto &pr : std::as_const(w.symbols)) {
            QQuickItem *t = pr.first;
            const Owner o = ownerOf(t, screen);
            QColor back;
            if (t->property("plated").toBool()) {
                back = t->property("plateColour").value<QColor>();
            } else {
                const QRectF mr = t->mapRectToItem(screen, QRectF(0, 0, t->width(), t->height()))
                                      .intersected(QRectF(0, 0, screen->width(), screen->height()));
                const QRect pr2 = QRect(int(mr.x() * kx), int(mr.y() * ky), qMax(1, int(mr.width() * kx)), qMax(1, int(mr.height() * ky)))
                                      .intersected(img.rect());
                if (pr2.isEmpty())
                    continue;
                QList<QRgb> px;
                const int step = qMax(1, int(qSqrt(double(pr2.width()) * pr2.height() / 3000.0)));
                for (int y = pr2.top(); y <= pr2.bottom(); y += step) {
                    const QRgb *line = reinterpret_cast<const QRgb *>(img.constScanLine(y));
                    for (int x = pr2.left(); x <= pr2.right(); x += step)
                        px << line[x];
                }
                std::sort(px.begin(), px.end(), [](QRgb a, QRgb b) { return lum(a) < lum(b); });
                back = QColor::fromRgb(px.at(px.size() / 2));                  // mostly what the lamps sit on
            }
            const QVariant cv0 = t->property("lampColours");
            const QVariantList cols = cv0.userType() == qMetaTypeId<QJSValue>() ? cv0.value<QJSValue>().toVariant().toList() : cv0.toList();
            double worst = 1e9; QString worstName;
            for (const QVariant &cv : cols) {
                const QColor c = cv.value<QColor>().isValid() ? cv.value<QColor>() : QColor(cv.toString());
                const double r = ratio(lum(c.rgb()), lum(back.rgb()));
                if (r < worst) { worst = r; worstName = c.name(QColor::HexRgb).toUpper(); }
            }
            if (worst > 1e8)
                continue;
            const QString what = night ? QStringLiteral("Lamp contrast at night") : QStringLiteral("Lamp contrast by day");
            m_rendered << (worst < 3.0
                ? issue("block", what, QStringLiteral("A lit lamp (%1) has a contrast of %2:1 against what is behind it, under 3:1: use a darker background behind the lamps item")
                                           .arg(worstName).arg(worst, 0, 'f', 1), o.id)
                : issue("pass", what, QStringLiteral("Lowest lamp contrast %1:1, fine").arg(worst, 0, 'f', 1), o.id));
        }
    }

    // ---- night glare: large bright areas in the night picture ----
    if (night && haveImg) {
        qint64 bright = 0, total = 0;
        for (int y = 0; y < img.height(); y += 4) {
            const QRgb *line = reinterpret_cast<const QRgb *>(img.constScanLine(y));
            for (int x = 0; x < img.width(); x += 4, ++total)
                bright += lum(line[x]) > kBrightLum;
        }
        const double share = total > 0 ? double(bright) / total : 0;
        m_rendered << (share > kGlareShare
            ? issue("warn", QStringLiteral("Night glare"),
                    QStringLiteral("%1 % of the night screen is bright (over %2 % can dazzle at night): darken the night colours")
                        .arg(qRound(share * 100)).arg(qRound(kGlareShare * 100)))
            : issue("pass", QStringLiteral("Night glare"), QStringLiteral("%1 % of the night screen is bright, fine").arg(qRound(share * 100))));
    }
}

void StudioChecks::finish()
{
    QVariantList all = ThemePackage::standardsIssues(m_studio.doc());
    all += m_rendered;
    auto rank = [](const QVariant &v) {
        const QString l = v.toMap().value("level").toString();
        return l == QLatin1String("block") ? 0 : (l == QLatin1String("warn") ? 1 : 2);
    };
    std::stable_sort(all.begin(), all.end(), [&rank](const QVariant &a, const QVariant &b) { return rank(a) < rank(b); });
    m_results = all;
    m_checkedDoc = m_studio.doc();
    m_hasRun = true;
    m_stale = false;
    m_checkedAt = QTime::currentTime().toString(QStringLiteral("HH:mm"));
    emit changed();
}

QVariantList StudioChecks::touchTargets(QQuickItem *screen, double pxPerMm) const
{
    QVariantList out;
    if (!screen || pxPerMm <= 0)
        return out;
    Walk w{ screen, {}, {}, {} };
    walk(screen, 1.0, w);
    const double area = screen->width() * screen->height();
    for (const auto &pr : std::as_const(w.mouse)) {
        QQuickItem *m = pr.first;
        const QRectF r = m->mapRectToItem(screen, QRectF(0, 0, m->width(), m->height()))
                             .intersected(QRectF(0, 0, screen->width(), screen->height()));
        if (r.width() < 2 || r.height() < 2 || r.width() * r.height() > area * 0.5)
            continue;                               // nothing to tap, or a whole-screen catcher
        const double mm = qMin(r.width(), r.height()) / pxPerMm;
        out << QVariantMap{ { "x", r.x() }, { "y", r.y() }, { "w", r.width() }, { "h", r.height() },
                            { "mm", mm }, { "ok", mm >= kTouchMm }, { "menu", ownerOf(m, screen).menu } };
    }
    return out;
}

bool StudioChecks::passedFor(const ThemeDoc &doc, QString *why) const
{
    if (!m_hasRun || !(m_checkedDoc == doc)) {
        *why = QStringLiteral("the checks have not been run on this version of the theme");
        return false;
    }
    for (const QVariant &v : m_results) {
        const QVariantMap m = v.toMap();
        if (m.value("level") == QLatin1String("block")) {
            *why = m.value("text").toString();
            return false;
        }
    }
    return true;
}
