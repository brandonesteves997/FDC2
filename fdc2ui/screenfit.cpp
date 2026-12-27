// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "screenfit.h"

#include <QVector>
#include <QtMath>

namespace {
constexpr double kSame = 0.01;                 // shapes within 1 % are the same screen
bool same(double a, double b) { return a <= 0 || b <= 0 || qAbs(a / b - 1.0) < kSame; }

int root(QVector<int> &p, int i) { while (p[i] != i) i = p[i] = p[p[i]]; return i; }
}

namespace ScreenFit {

double aspectOf(double w, double h, const QString &profileId)
{
    if (w > 0 && h > 0)
        return w / h;
    static const QRegularExpression rx(QStringLiteral("(\\d{3,4})x(\\d{3,4})"));
    const QRegularExpressionMatch m = rx.match(profileId);
    return m.hasMatch() && m.captured(2).toDouble() > 0 ? m.captured(1).toDouble() / m.captured(2).toDouble() : 0.0;
}

QRectF frame(double da, double sa)
{
    if (same(da, sa))
        return QRectF(0, 0, 1, 1);
    const double h = qMax(1.0, sa / da), w = h * da / sa;
    return QRectF((1 - w) / 2, (1 - h) / 2, w, h);
}

bool hasPicture(const QVariantList &items, bool background)
{
    if (background)
        return true;
    for (const QVariant &v : items) {
        const QVariantMap m = v.toMap();
        if (m.value("type").toString() == QLatin1String("picture") && m.value("w").toDouble() * m.value("h").toDouble() > 0.6)
            return true;
    }
    return false;
}

QVariantList rects(const QVariantList &items, double da, double sa, bool picture)
{
    const int n = items.size();
    QVector<QRectF> r(n);
    for (int i = 0; i < n; ++i) {
        const QVariantMap m = items.at(i).toMap();
        r[i] = QRectF(m.value("x").toDouble(), m.value("y").toDouble(), m.value("w").toDouble(), m.value("h").toDouble());
    }
    if (!same(da, sa)) {
        QVector<bool> big(n);                                             // a backdrop: it covers most of the design
        for (int i = 0; i < n; ++i)
            big[i] = r[i].width() * r[i].height() > 0.6;
        if (!picture) {
            // spread out: middles keep their fraction of the screen, sizes shrink on one side to keep the item's shape
            const double kx = qMin(1.0, da / sa), ky = qMin(1.0, sa / da);
            for (int i = 0; i < n; ++i) {
                if (big[i])
                    continue;
                const QPointF c = r[i].center();
                r[i] = QRectF(c.x() - r[i].width() * kx / 2, c.y() - r[i].height() * ky / 2, r[i].width() * kx, r[i].height() * ky);
            }
        } else {
            const QVector<QRectF> was = r;
            const QRectF f = frame(da, sa);
            for (QRectF &q : r)
                q = QRectF(f.x() + q.x() * f.width(), f.y() + q.y() * f.height(), q.width() * f.width(), q.height() * f.height());
            // items that sit on each other (the middle of one inside the other) are one group
            QVector<int> p(n);
            for (int i = 0; i < n; ++i)
                p[i] = i;
            for (int i = 0; i < n; ++i)
                for (int j = i + 1; j < n; ++j)
                    if (!big[i] && !big[j] && (was[i].contains(was[j].center()) || was[j].contains(was[i].center())))
                        p[root(p, i)] = root(p, j);
            for (int g = 0; g < n; ++g) {
                if (root(p, g) != g || big[g])
                    continue;
                QRectF box;
                for (int i = 0; i < n; ++i)
                    if (root(p, i) == g)
                        box = box.isNull() ? r[i] : box.united(r[i]);
                // what hung off the design on purpose may still hang off by as much
                QRectF own;
                for (int i = 0; i < n; ++i)
                    if (root(p, i) == g)
                        own = own.isNull() ? was[i] : own.united(was[i]);
                const double l = qMin(0.0, own.left()) * f.width(), t = qMin(0.0, own.top()) * f.height();
                const double R = 1 + qMax(0.0, own.right() - 1) * f.width(), B = 1 + qMax(0.0, own.bottom() - 1) * f.height();
                const double k = qMin(1.0, qMin((R - l) / box.width(), (B - t) / box.height()));     // too big for the screen: smaller
                const QPointF c = box.center();
                const double w = box.width() * k, h = box.height() * k;
                const double nx = qBound(l, c.x() - w / 2, qMax(l, R - w)), ny = qBound(t, c.y() - h / 2, qMax(t, B - h));
                for (int i = 0; i < n; ++i)
                    if (root(p, i) == g)
                        r[i] = QRectF(nx + (r[i].x() - box.x()) * k, ny + (r[i].y() - box.y()) * k, r[i].width() * k, r[i].height() * k);
            }
        }
    }
    QVariantList out;
    for (const QRectF &q : r)
        out << QVariantMap{ { "x", q.x() }, { "y", q.y() }, { "w", q.width() }, { "h", q.height() } };
    return out;
}

QVariantMap picturePlace(const QVariantMap &place, double pa, double da, double sa)
{
    if (same(da, sa) || pa <= 0)
        return place;
    const QRectF f = frame(da, sa);
    // how tall the picture is drawn (in screen heights): covering the design's frame, and covering the screen by itself
    const double inFrame = qMax(f.width() * sa / pa, f.height()), alone = qMax(sa / pa, 1.0);
    QVariantMap p = place;
    p["s"] = place.value("s", 1.0).toDouble() * inFrame / alone;
    p["x"] = place.value("x", 0.0).toDouble() * f.width();
    p["y"] = place.value("y", 0.0).toDouble() * f.height();
    return p;
}

} // namespace ScreenFit
