// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "visualiseritem.h"
#include "audiospectrum.h"

#include <QPainter>
#include <QPainterPath>
#include <QQuickWindow>
#include <QSGGeometryNode>
#include <QSGImageNode>
#include <QSGRendererInterface>
#include <QSGVertexColorMaterial>
#include <QtMath>
#include <algorithm>
#include <cmath>

namespace {
constexpr float kPi = 3.14159265f;
inline float clampf(float v, float a, float b) { return v < a ? a : (v > b ? b : v); }
QColor mix(const QColor &a, const QColor &b, float t)
{
    return QColor::fromRgbF(a.redF() + (b.redF() - a.redF()) * t, a.greenF() + (b.greenF() - a.greenF()) * t,
                            a.blueF() + (b.blueF() - a.blueF()) * t, a.alphaF() + (b.alphaF() - a.alphaF()) * t);
}
QColor scaled(const QColor &c, float k, float alpha = 1.0f)
{
    return QColor::fromRgbF(clampf(c.redF() * k, 0, 1), clampf(c.greenF() * k, 0, 1), clampf(c.blueF() * k, 0, 1),
                            clampf(c.alphaF() * alpha, 0, 1));
}
}

VisualiserItem::VisualiserItem(QQuickItem *parent) : QQuickItem(parent)
{
    setFlag(ItemHasContents, true);
    m_clock.start();
    // a setting changed while no sound is coming in (the Studio before it starts, a paused car): draw once anyway
    connect(this, &VisualiserItem::changed, this, [this] {
        if (!m_spec || m_spec->status() == "off") { sample(m_clock.elapsed() / 1000.0, 0); build(); update(); }
    });
    connect(this, &QQuickItem::widthChanged, this, [this] { build(); update(); });
    connect(this, &QQuickItem::heightChanged, this, [this] { build(); update(); });
}

QObject *VisualiserItem::spectrum() const { return m_spec.data(); }

void VisualiserItem::setSpectrum(QObject *s)
{
    auto *sp = qobject_cast<AudioSpectrum *>(s);
    if (sp == m_spec)
        return;
    if (m_spec)
        disconnect(m_spec, nullptr, this, nullptr);
    m_spec = sp;
    if (m_spec)
        connect(m_spec, &AudioSpectrum::frame, this, &VisualiserItem::onFrame);
    emit changed();
}

void VisualiserItem::onFrame()
{
    if (!m_running || !isVisible())
        return;
    const qreal now = m_clock.elapsed() / 1000.0;
    const qreal dt = m_lastT < 0 ? 0.033 : qBound(0.0, now - m_lastT, 0.2);
    m_lastT = now;
    sample(now, dt);
    build();
    update();
    emit frameDone();
}

// the energy of the first switched-on custom band with this action (found = false when there is none)
qreal VisualiserItem::bandEnergy(const QString &act, bool *found) const
{
    *found = false;
    if (!m_spec)
        return 0;
    for (const QVariant &v : m_bands) {
        const QVariantMap b = v.toMap();
        if (!b.value("on").toBool() || b.value("act").toString() != act)
            continue;
        *found = true;
        return qBound(0.0, m_spec->energy(b.value("from").toReal(), b.value("to").toReal()) * m_gain, 1.5);
    }
    return 0;
}

void VisualiserItem::sample(qreal now, qreal dt)
{
    m_t = now;
    const int n = qBound(4, m_count, 96);
    if (m_cols.size() != n) { m_cols.fill(0, n); m_hist.clear(); }

    qreal lo = 30, hi = 16000;
    for (const QVariant &v : m_bands) {                          // a custom "height" band: the bars spread over it
        const QVariantMap b = v.toMap();
        if (b.value("on").toBool() && b.value("act").toString() == "height") {
            lo = qMax(10.0, qMin(b.value("from").toReal(), b.value("to").toReal()));
            hi = qMax(lo * 1.05, qMax(b.value("from").toReal(), b.value("to").toReal()));
            break;
        }
    }
    const qreal level = m_spec ? m_spec->level() * m_gain : 0;
    m_quiet = level < 0.05 ? m_quiet + dt : 0;
    const float idleK = m_idle ? clampf(float((m_quiet - 0.8) / 1.5), 0, 1) : 0;
    const float keep = clampf(float(m_smoothing), 0, 0.95f);
    for (int c = 0; c < n; ++c) {
        float v = 0;
        if (m_spec) {
            const qreal f0 = lo * std::pow(hi / lo, qreal(c) / n), f1 = lo * std::pow(hi / lo, qreal(c + 1) / n);
            v = float(m_spec->energy(f0, f1) * m_gain);
        }
        if (idleK > 0)
            v = v * (1 - idleK) + idleK * float(0.12 + 0.08 * std::sin(now * 1.6 + c * 0.45) + 0.05 * std::sin(now * 0.7 - c * 0.21));
        m_cols[c] += (clampf(v, 0, 1.4f) - m_cols[c]) * (1 - keep);
    }

    bool fMove, fGlow, fPulse;
    const qreal eMove = bandEnergy("move", &fMove), eGlow = bandEnergy("glow", &fGlow), ePulse = bandEnergy("pulse", &fPulse);
    m_moveNow = fMove ? 0.3 + 1.7 * eMove : 1.0;
    const qreal glowWant = fGlow ? eGlow : qMin(1.0, level * 1.6 + (idleK > 0 ? 0.3 : 0));
    const qreal pulseWant = fPulse ? ePulse : (m_spec ? m_spec->beat() * 0.35 : 0);
    m_glowNow += (glowWant - m_glowNow) * 0.3;
    m_pulseNow += (pulseWant - m_pulseNow) * (pulseWant > m_pulseNow ? 0.6 : 0.15);
    m_turn = std::fmod(m_turn + m_spin * m_moveNow * dt, 360.0);

    // the frequency grid (bars, rings, balls with rows): every cell its own slice of the sound, bass front left
    const int dr = depthRows();
    if (m_rowMode == "grid" && dr > 1 && (m_style == "bars" || m_style == "sphere")) {
        const int total = dr * n;
        if (m_grid.size() != dr || m_grid[0].size() != n) m_grid = QVector<QVector<float>>(dr, QVector<float>(n, 0));
        for (int r = 0; r < dr; ++r)
            for (int c = 0; c < n; ++c) {
                const int idx = r * n + c;
                const qreal f0 = lo * std::pow(hi / lo, qreal(idx) / total), f1 = lo * std::pow(hi / lo, qreal(idx + 1) / total);
                float v = m_spec ? float(m_spec->energy(f0, f1) * m_gain) : 0;
                if (idleK > 0)
                    v = v * (1 - idleK) + idleK * float(0.12 + 0.08 * std::sin(now * 1.6 + c * 0.45 + r * 0.6));
                m_grid[r][c] += (clampf(v, 0, 1.4f) - m_grid[r][c]) * (1 - keep);
            }
    }
    // rows rolling back in time (stacked lines, terrain, bars and so on in "time"): about 15 rows a second at speed 1
    const int rows = qBound(2, m_rows, 64);
    if (m_hist.isEmpty())
        for (int r = 0; r < rows; ++r)
            m_hist.append(QVector<float>(n, 0));
    m_scroll += dt * 15 * m_speed * m_moveNow;
    while (m_scroll >= 1) {
        m_hist.prepend(m_cols);
        m_scroll -= 1;
    }
    while (m_hist.size() > rows)
        m_hist.removeLast();
    while (m_hist.size() < rows)
        m_hist.append(QVector<float>(n, 0));
}

// ---------------------------------------------------------------- S3v: rows in depth
int VisualiserItem::depthRows() const
{
    if (!m_3d || (m_style != "bars" && m_style != "sphere")) return 1;
    const int n = qMax(1, int(m_cols.size()));
    return qBound(1, m_rows, qMax(1, qMin(64, 4096 / n)));     // up to 4096 bars, so a head unit keeps up
}
// what row r of rows shows: the sound now (0), a moment earlier (time), its own slice of the sound (grid), or an
// echo of the front row, lower towards the back
QVector<float> VisualiserItem::rowVals(int r, int rows) const
{
    if (r == 0 && m_rowMode != "grid") return m_cols;
    if (m_rowMode == "grid" && r < m_grid.size()) return m_grid[r];
    if (m_rowMode == "echo") {
        QVector<float> v = m_cols;
        const float k = 1.0f - 0.75f * float(r) / qMax(1, rows - 1);
        for (float &x : v) x *= k;
        return v;
    }
    if (m_hist.isEmpty()) return m_cols;
    return m_hist[qMin(r - 1, int(m_hist.size()) - 1)];
}
float VisualiserItem::rowFreq(int r, int c, int rows, int n) const
{
    if (m_rowMode == "grid" && rows > 1) return float(r * n + c) / qMax(1, rows * n - 1);
    return n > 1 ? float(c) / (n - 1) : 0;
}

// ---------------------------------------------------------------- the camera
QPointF VisualiserItem::project(const P3 &p, float *depth) const
{
    const float w = float(width()), h = float(height());
    if (!m_3d) {                                  // flat: rows further back sit higher up
        *depth = p.z;
        return QPointF(w / 2 + m_ox + (p.x - m_cx) * m_scale, h / 2 + m_oy - ((p.y - m_cy) + p.z * 0.55f) * m_scale);
    }
    const float x = p.x - m_cx, y = p.y - m_cy, z = p.z - m_cz;
    const float x1 = x * m_cosY + z * m_sinY;
    const float z1 = -x * m_sinY + z * m_cosY;
    const float y2 = y * m_cosP + z1 * m_sinP;
    const float z2 = -y * m_sinP + z1 * m_cosP;
    const float s = m_dist / std::max(0.15f, m_dist + z2);
    *depth = z2;
    return QPointF(w / 2 + m_ox + x1 * s * m_scale, h / 2 + m_oy - y2 * s * m_scale);
}

float VisualiserItem::depth01(float d) const
{
    return clampf((d + m_zFar) / (2 * m_zFar), 0, 1);
}

QColor VisualiserItem::colourAt(float freq01, float h01, float d01) const
{
    const float t = m_colourBy == "height" ? clampf(h01, 0, 1) : (m_colourBy == "depth" ? d01 : freq01);
    QColor c = t < 0.5f ? mix(m_cLow, m_cMid, t * 2) : mix(m_cMid, m_cHigh, (t - 0.5f) * 2);
    const float bright = 0.75f + 0.45f * float(m_glowNow);
    const float fogA = 1.0f - float(m_fog) * d01 * 0.9f;
    return scaled(c, bright, fogA);
}

// ---------------------------------------------------------------- adding things to draw
void VisualiserItem::addLine(const QVector<P3> &pts, const QVector<float> &freq, const QVector<float> &hh, float width)
{
    QPointF prev;
    float dPrev = 0;
    for (int i = 0; i < pts.size(); ++i) {
        float d;
        const QPointF q = project(pts[i], &d);
        if (i > 0) {
            Prim pr;
            pr.line = true;
            pr.depth = (d + dPrev) / 2 - 0.0005f;        // just in front of the fill of the same piece
            pr.width = width;
            pr.pts = { prev, q };
            pr.cols = { colourAt(freq[i - 1], hh[i - 1], depth01(dPrev)), colourAt(freq[i], hh[i], depth01(d)) };
            m_prims.append(pr);
        }
        prev = q;
        dPrev = d;
    }
}

void VisualiserItem::addPoly(const QVector<P3> &pts, const QVector<QColor> &cols)
{
    Prim pr;
    pr.line = false;
    pr.width = 0;
    float dsum = 0;
    for (const P3 &p : pts) {
        float d;
        pr.pts.append(project(p, &d));
        dsum += d;
    }
    pr.depth = dsum / pts.size();
    const float fogA = 1.0f - float(m_fog) * depth01(pr.depth) * 0.9f;
    for (const QColor &c : cols)
        pr.cols.append(scaled(c, 1.0f, fogA));
    m_prims.append(pr);
}

void VisualiserItem::addPoly(const QVector<P3> &pts, const QColor &c, float shade)
{
    QVector<QColor> cols(pts.size(), scaled(c, shade));
    addPoly(pts, cols);
}

// what hides the lines behind a piece of line: a strip from it down to the floor
void VisualiserItem::addFillUnder(const QVector<P3> &pts)
{
    if (!m_hide || m_cFill.alpha() == 0)
        return;
    for (int i = 1; i < pts.size(); ++i) {
        const P3 &a = pts[i - 1], &b = pts[i];
        QVector<QColor> cols(4, m_cFill);
        QVector<P3> q{ a, b, P3{ b.x, std::min(0.0f, b.y), b.z }, P3{ a.x, std::min(0.0f, a.y), a.z } };
        if (m_mirror) { q[2].y = 2 * m_cy - b.y; q[3].y = 2 * m_cy - a.y; }
        // no fog on the fill: it must hide what is behind even far away
        Prim pr;
        pr.line = false;
        pr.width = 0;
        float dsum = 0;
        for (const P3 &p : q) { float d; pr.pts.append(project(p, &d)); dsum += d; }
        pr.depth = dsum / 4;
        pr.cols = cols;
        m_prims.append(pr);
    }
}

// a box standing on four bottom corners (in order round it), shaded by which way each face looks
void VisualiserItem::addBox(const P3 *b, float height, const QColor &cBottom, const QColor &cTop)
{
    P3 t[4];
    for (int i = 0; i < 4; ++i) t[i] = P3{ b[i].x, b[i].y + height, b[i].z };
    const float lx = 0.35f, ly = 0.8f, lz = -0.48f;              // light from above, in front, a little to the right
    auto shadeOf = [&](float nx, float ny, float nz) {
        const float l = std::sqrt(nx * nx + ny * ny + nz * nz);
        if (l < 1e-6f) return 1.0f;
        return 0.55f + 0.6f * std::max(0.0f, (nx * lx + ny * ly + nz * lz) / l);
    };
    const QColor top = scaled(cTop, shadeOf(0, 1, 0));
    addPoly({ t[0], t[1], t[2], t[3] }, QVector<QColor>(4, top));
    for (int i = 0; i < 4; ++i) {
        const int j = (i + 1) % 4;
        // the outward normal of the side from corner i to j (corners go round anticlockwise seen from above)
        const float ex = b[j].x - b[i].x, ez = b[j].z - b[i].z;
        const float sh = shadeOf(ez, 0, -ex);
        addPoly({ b[i], b[j], t[j], t[i] }, { scaled(cBottom, sh), scaled(cBottom, sh), scaled(cTop, sh), scaled(cTop, sh) });
    }
}

void VisualiserItem::addDot(const P3 &p, const QColor &c, float size)
{
    float d;
    const QPointF q = project(p, &d);
    Prim pr;
    pr.line = true;
    pr.depth = d;
    pr.width = size;
    pr.pts = { q, q };                          // the same point twice: drawn as a square dot
    const float fogA = 1.0f - float(m_fog) * depth01(d) * 0.9f;
    pr.cols = { scaled(c, 1, fogA), scaled(c, 1, fogA) };
    m_prims.append(pr);
}

void VisualiserItem::buildFloor(float halfW, float zNear, float zFar)
{
    if (!m_3d || !m_floor || m_cFloor.alpha() == 0)
        return;
    const int nx = 10, nz = 8;
    auto floorLine = [&](P3 a, P3 b) {
        float da, db;
        const QPointF qa = project(a, &da), qb = project(b, &db);
        Prim pr;
        pr.line = true;
        pr.depth = 1e6f;                          // always furthest back: the floor is under everything
        pr.width = 1.2f;
        pr.pts = { qa, qb };
        pr.cols = { scaled(m_cFloor, 1, 1 - float(m_fog) * depth01(da) * 0.9f), scaled(m_cFloor, 1, 1 - float(m_fog) * depth01(db) * 0.9f) };
        m_prims.append(pr);
    };
    for (int i = 0; i <= nx; ++i) {
        const float x = -halfW + 2 * halfW * i / nx;
        floorLine(P3{ x, 0, zNear }, P3{ x, 0, zFar });
    }
    for (int k = 0; k <= nz; ++k) {
        const float z = zNear + (zFar - zNear) * k / nz;
        floorLine(P3{ -halfW, 0, z }, P3{ halfW, 0, z });
    }
}

// ---------------------------------------------------------------- the styles
void VisualiserItem::buildBars()
{
    const int n = m_cols.size();
    const float hMax = 0.9f * float(m_size);
    const float lw = float(m_lineW);
    if (m_variant == "ring") {
        const float r0 = 0.34f, slice = 2 * kPi / n, half = slice * (1 - clampf(float(m_gap), 0, 0.9f)) / 2;
        if (!m_3d) {
            for (int c = 0; c < n; ++c) {
                const float a = kPi / 2 - (c + 0.5f) * slice, len = m_cols[c] * hMax * 0.6f + 0.01f;
                const float f = n > 1 ? float(c) / (n - 1) : 0;
                const float ra = r0, rb = r0 + len;
                addPoly({ P3{ ra * std::cos(a - half), ra * std::sin(a - half), 0 }, P3{ rb * std::cos(a - half), rb * std::sin(a - half), 0 },
                          P3{ rb * std::cos(a + half), rb * std::sin(a + half), 0 }, P3{ ra * std::cos(a + half), ra * std::sin(a + half), 0 } },
                        { colourAt(f, 0, 0), colourAt(f, m_cols[c], 0), colourAt(f, m_cols[c], 0), colourAt(f, 0, 0) });
            }
            return;
        }
        // S3v: rows = rings, one round another (the front row, the sound now, is the inner ring)
        const int rows = depthRows();
        // the outer ring sits where a single ring does; the rows step in from it (front row = outer ring)
        float deep = 0.05f + 0.12f * float(m_depth), pitch = deep * 1.35f;
        if (rows > 1 && 0.72f - (rows - 1) * pitch < 0.18f) { pitch = (0.72f - 0.18f) / (rows - 1); deep = pitch / 1.35f; }
        for (int r = rows - 1; r >= 0; --r) {
            const QVector<float> v = rowVals(r, rows);
            const float Rr = 0.72f - r * pitch, sliceR = slice, halfR = half;
            for (int c = 0; c < n; ++c) {
                const float a = (c + 0.5f) * sliceR, f = rowFreq(r, c, rows, n);
                const float ri = Rr - deep / 2, ro = Rr + deep / 2;
                P3 b[4] = { P3{ ri * std::cos(a - halfR), 0, ri * std::sin(a - halfR) }, P3{ ri * std::cos(a + halfR), 0, ri * std::sin(a + halfR) },
                            P3{ ro * std::cos(a + halfR), 0, ro * std::sin(a + halfR) }, P3{ ro * std::cos(a - halfR), 0, ro * std::sin(a - halfR) } };
                const float hgt = v[c] * hMax + 0.01f;
                addBox(b, hgt, colourAt(f, 0, float(r) / qMax(1, rows)), colourAt(f, v[c], float(r) / qMax(1, rows)));
            }
        }
        buildFloor(1.1f, -1.1f, 1.1f);
        return;
    }
    const float step = 2.0f / n, bw = step * (1 - clampf(float(m_gap), 0, 0.9f));
    const bool blocks = m_variant != "flat" && m_3d;
    // S3v: rows in depth: 1 row, or a grid of rows x bars (square cells, Depth spaces them)
    const int rows = depthRows();
    const float pitch = rows > 1 ? step * float(qMax(0.3, m_depth)) : 0;
    const float bd = !blocks ? 0 : (rows > 1 ? std::max(0.01f, pitch * (1 - clampf(float(m_gap), 0, 0.9f))) : std::max(0.02f, bw * float(m_depth) * 1.2f));
    for (int r = rows - 1; r >= 0; --r) {
        const QVector<float> v = rowVals(r, rows);
        const float z0 = r * pitch, d01 = rows > 1 ? float(r) / (rows - 1) : 0.3f;
        for (int c = 0; c < n; ++c) {
            const float x0 = -1 + c * step + (step - bw) / 2, x1 = x0 + bw;
            const float hgt = v[c] * hMax + 0.004f;
            const float f = rowFreq(r, c, rows, n);
            const float y0 = m_mirror ? hMax / 2 - hgt / 2 : 0, y1 = y0 + hgt;
            const QColor cb = colourAt(f, 0, d01), ct = colourAt(f, v[c], d01);
            if (blocks) {
                P3 b[4] = { P3{ x0, y0, z0 }, P3{ x0, y0, z0 + bd }, P3{ x1, y0, z0 + bd }, P3{ x1, y0, z0 } };
                addBox(b, hgt, cb, ct);
                if (lw > 0.5f && rows * n <= 512)   // a bright edge along the top front (not on big grids: too busy)
                    addLine({ P3{ x0, y1, z0 }, P3{ x1, y1, z0 } }, { f, f }, { v[c], v[c] }, std::max(1.0f, lw * 0.6f));
            } else if (m_3d && rows > 1) {
                addPoly({ P3{ x0, y0, z0 }, P3{ x1, y0, z0 }, P3{ x1, y1, z0 }, P3{ x0, y1, z0 } }, { cb, cb, ct, ct });
            } else {
                addPoly({ P3{ x0, y0, 0 }, P3{ x1, y0, 0 }, P3{ x1, y1, 0 }, P3{ x0, y1, 0 } }, { cb, cb, ct, ct });
            }
        }
    }
    buildFloor(1.15f, -0.2f, std::max(1.2f, rows * pitch + 0.2f));
}

void VisualiserItem::buildLines()
{
    const int n = m_cols.size();
    const float hMax = 0.9f * float(m_size);
    const float lw = std::max(1.0f, float(m_lineW));
    auto rowPts = [&](const QVector<float> &v, float z, float sign, QVector<P3> *pts, QVector<float> *fr, QVector<float> *hh) {
        for (int c = 0; c < n; ++c) {
            const float x = -1 + 2.0f * c / (n - 1);
            const float y = m_mirror ? hMax / 2 + sign * v[c] * hMax / 2 : v[c] * hMax;
            pts->append(P3{ x, y, z });
            fr->append(float(c) / (n - 1));
            hh->append(v[c]);
        }
    };
    if (m_variant != "stacked") {                 // one wave
        for (float sign : { 1.0f, -1.0f }) {
            if (sign < 0 && !m_mirror) break;
            QVector<P3> pts; QVector<float> fr, hh;
            rowPts(m_cols, 0, sign, &pts, &fr, &hh);
            // a soft area under the wave
            for (int c = 1; c < n; ++c) {
                const float base = m_mirror ? hMax / 2 : 0;
                QColor a = colourAt(fr[c - 1], hh[c - 1], 0.3f), b = colourAt(fr[c], hh[c], 0.3f);
                QColor a0 = a, b0 = b;
                a.setAlphaF(a.alphaF() * 0.28); b.setAlphaF(b.alphaF() * 0.28); a0.setAlphaF(0); b0.setAlphaF(0);
                addPoly({ pts[c - 1], pts[c], P3{ pts[c].x, base, 0 }, P3{ pts[c - 1].x, base, 0 } }, { a, b, b0, a0 });
            }
            addLine(pts, fr, hh, lw);
        }
        buildFloor(1.15f, -0.4f, 1.0f);
        return;
    }
    const int rows = m_hist.size() + 1;
    const float zLen = 2.0f * float(m_depth), gapZ = zLen / rows;
    const float frac = float(m_scroll);
    for (int r = rows - 1; r >= 0; --r) {
        const QVector<float> &v = r == 0 ? m_cols : m_hist[r - 1];
        const float z = r == 0 ? 0 : (r + frac) * gapZ;
        QVector<P3> pts; QVector<float> fr, hh;
        rowPts(v, z, 1, &pts, &fr, &hh);
        if (m_colourBy == "depth")
            for (float &f : fr) f = float(r) / rows;
        addFillUnder(pts);
        addLine(pts, fr, hh, lw * (r == 0 ? 1.0f : 0.8f));
    }
    buildFloor(1.15f, 0, zLen);
}

void VisualiserItem::buildTerrain()
{
    const int n = m_cols.size();
    const float hMax = 0.75f * float(m_size);
    const bool spiky = m_variant == "spiky";
    const int rows = m_hist.size() + 1;
    const float zLen = 2.0f * float(m_depth), gapZ = zLen / rows;
    const float frac = float(m_scroll);
    const float lw = std::max(1.0f, float(m_lineW) * 0.7f);
    QVector<QVector<P3>> grid(rows);
    QVector<QVector<float>> vals(rows);
    for (int r = 0; r < rows; ++r) {
        const QVector<float> &v = r == 0 ? m_cols : m_hist[r - 1];
        const float z = r == 0 ? 0 : (r + frac) * gapZ;
        for (int c = 0; c < n; ++c) {
            // the middle is the bass, rising to the highs at both edges: a valley look like the references
            const float m = std::abs(2.0f * c - (n - 1)) / std::max(1, n - 1);
            float h = v[qBound(0, int(m * (n - 1) + 0.5f), n - 1)];
            if (spiky) h = std::pow(h, 1.6f) * 1.35f;
            grid[r].append(P3{ -1 + 2.0f * c / (n - 1), h * hMax, z });
            vals[r].append(h);
        }
    }
    auto fq = [&](int c) { return std::abs(2.0f * c - (n - 1)) / (n - 1); };
    for (int r = rows - 1; r >= 1; --r) {
        for (int c = 0; c + 1 < n; ++c) {
            const P3 &a = grid[r - 1][c], &b = grid[r - 1][c + 1], &d = grid[r][c], &e = grid[r][c + 1];
            if (spiky) {                              // two shaded faces for each cell
                const float hm = (vals[r - 1][c] + vals[r - 1][c + 1] + vals[r][c] + vals[r][c + 1]) / 4;
                const QColor col = colourAt(fq(c), hm, float(r) / rows);
                // shade by slope: steeper faces darker
                const float s1 = 1.15f - clampf(std::abs(b.y - a.y) * 3 + std::abs(d.y - a.y) * 1.5f, 0, 0.7f);
                const float s2 = 1.15f - clampf(std::abs(e.y - d.y) * 3 + std::abs(e.y - b.y) * 1.5f, 0, 0.7f);
                addPoly({ a, b, d }, col, s1);
                addPoly({ b, e, d }, col, s2);
            } else if (m_hide && m_cFill.alpha() > 0) {
                addPoly({ a, b, e, d }, QVector<QColor>(4, m_cFill));
            }
        }
    }
    for (int r = 0; r < rows; ++r) {                       // lines across
        QVector<float> fr, hh;
        for (int c = 0; c < n; ++c) { fr.append(m_colourBy == "depth" ? float(r) / rows : fq(c)); hh.append(vals[r][c]); }
        addLine(grid[r], fr, hh, spiky ? lw * 0.6f : lw);
    }
    for (int c = 0; c < n; ++c) {                          // lines back in time
        QVector<P3> pts; QVector<float> fr, hh;
        for (int r = 0; r < rows; ++r) { pts.append(grid[r][c]); fr.append(m_colourBy == "depth" ? float(r) / rows : fq(c)); hh.append(vals[r][c]); }
        addLine(pts, fr, hh, spiky ? lw * 0.6f : lw * 0.8f);
    }
}

void VisualiserItem::buildSphere()
{
    const int n = m_cols.size();
    const float R0 = 0.5f * float(m_size);
    const float lw = std::max(1.0f, float(m_lineW));
    const bool dots = m_variant == "dots";
    auto valAt = [&](float a01) {                           // round the ball: bass at the front, highs at the back
        const float m = a01 < 0.5f ? a01 * 2 : (1 - a01) * 2;
        return m_cols[qBound(0, int(m * (n - 1) + 0.5f), n - 1)];
    };
    if (!m_3d) {
        const int pts = qMax(24, n * 2);
        for (int ring = 0; ring < 2; ++ring) {
            QVector<P3> p; QVector<float> fr, hh;
            const float base = ring == 0 ? R0 : R0 * 0.62f, amp = ring == 0 ? 0.55f : 0.3f;
            for (int i = 0; i <= pts; ++i) {
                const float a01 = float(i % pts) / pts, a = kPi / 2 - a01 * 2 * kPi + float(qDegreesToRadians(m_turn));
                const float v = valAt(a01), r = base * (1 + v * amp);
                p.append(P3{ r * std::cos(a), r * std::sin(a), 0 });
                fr.append(a01 < 0.5f ? a01 * 2 : (1 - a01) * 2);
                hh.append(v);
            }
            if (dots) {
                for (int i = 0; i < pts; ++i) addDot(p[i], colourAt(fr[i], hh[i], 0), lw * 1.6f);
            } else {
                if (ring == 1) for (float &h : hh) h *= 0.6f;
                addLine(p, fr, hh, ring == 0 ? lw : lw * 0.6f);
            }
        }
        return;
    }
    const int nLon = qBound(12, n, 48), nLat = qMax(6, nLon / 2);
    const float spinR = float(qDegreesToRadians(m_turn));
    // S3v: rows = balls inside the ball, smaller towards the middle; see-through so the inner ones show
    const int shells = depthRows();
    if (shells > 1) {
        for (int sh = shells - 1; sh >= 0; --sh) {
            const QVector<float> v = rowVals(sh, shells);
            const float k = 1.0f - 0.75f * float(sh) / shells;
            auto vAt = [&](float a01) { const float m = a01 < 0.5f ? a01 * 2 : (1 - a01) * 2;
                                        return v[qBound(0, int(m * (v.size() - 1) + 0.5f), int(v.size()) - 1)]; };
            QVector<QVector<P3>> gs(nLat + 1); QVector<QVector<float>> gvs(nLat + 1), gfs(nLat + 1);
            for (int i = 0; i <= nLat; ++i) {
                const float th = kPi * i / nLat, st = std::sin(th);
                for (int j = 0; j <= nLon; ++j) {
                    const float a01 = float(j % nLon) / nLon, ph = a01 * 2 * kPi + spinR * (sh % 2 ? -1.0f : 1.0f);
                    const float vv = vAt(a01), r = R0 * k * (1 + vv * 0.45f * (0.25f + 0.75f * st));
                    gs[i].append(P3{ r * st * std::cos(ph), r * std::cos(th), r * st * std::sin(ph) });
                    gvs[i].append(vv);
                    const float fm = a01 < 0.5f ? a01 * 2 : (1 - a01) * 2;
                    gfs[i].append(m_rowMode == "grid" ? (sh + fm) / shells : fm);
                }
            }
            if (dots) {
                for (int i = 1; i < nLat; ++i)
                    for (int j = 0; j < nLon; ++j) addDot(gs[i][j], colourAt(gfs[i][j], gvs[i][j], 0.5f), lw * 1.3f);
                continue;
            }
            for (int i = 1; i < nLat; ++i) addLine(gs[i], gfs[i], gvs[i], lw * 0.7f);
            for (int j = 0; j < nLon; ++j) {
                QVector<P3> p; QVector<float> fr, hh;
                for (int i = 0; i <= nLat; ++i) { p.append(gs[i][j]); fr.append(gfs[i][j]); hh.append(gvs[i][j]); }
                addLine(p, fr, hh, lw * 0.7f);
            }
        }
        return;
    }
    QVector<QVector<P3>> g(nLat + 1);
    QVector<QVector<float>> gv(nLat + 1), gf(nLat + 1);
    for (int i = 0; i <= nLat; ++i) {
        const float th = kPi * i / nLat, st = std::sin(th);
        for (int j = 0; j <= nLon; ++j) {
            const float a01 = float(j % nLon) / nLon, ph = a01 * 2 * kPi + spinR;
            const float v = valAt(a01);
            const float r = R0 * (1 + v * 0.45f * (0.25f + 0.75f * st));
            g[i].append(P3{ r * st * std::cos(ph), r * std::cos(th), r * st * std::sin(ph) });
            gv[i].append(v);
            gf[i].append(a01 < 0.5f ? a01 * 2 : (1 - a01) * 2);
        }
    }
    if (dots) {
        for (int i = 1; i < nLat; ++i)
            for (int j = 0; j < nLon; ++j)
                addDot(g[i][j], colourAt(gf[i][j], gv[i][j], 0.5f), lw * 1.5f);
        return;
    }
    if (m_hide && m_cFill.alpha() > 0)                       // the ball's surface hides the lines at its back
        for (int i = 0; i < nLat; ++i)
            for (int j = 0; j < nLon; ++j)
                addPoly({ g[i][j], g[i][j + 1], g[i + 1][j + 1], g[i + 1][j] }, QVector<QColor>(4, m_cFill));
    for (int i = 1; i < nLat; ++i)
        addLine(g[i], gf[i], gv[i], lw * 0.8f);
    for (int j = 0; j < nLon; ++j) {
        QVector<P3> p; QVector<float> fr, hh;
        for (int i = 0; i <= nLat; ++i) { p.append(g[i][j]); fr.append(gf[i][j]); hh.append(gv[i][j]); }
        addLine(p, fr, hh, lw * 0.8f);
    }
}

void VisualiserItem::build()
{
    m_prims.clear();
    const float w = float(width()), h = float(height());
    if (w < 4 || h < 4 || m_cols.isEmpty())
        return;
    const float hMax = 0.9f * float(m_size);
    const bool history = (m_style == "lines" && m_variant == "stacked") || m_style == "terrain";
    const float zLen = history ? 2.0f * float(m_depth) : 0;
    const float pulse = 1.0f + 0.22f * float(m_pulseNow);
    // where the camera turns round (the middle of what is drawn)
    const bool ring = m_style == "bars" && m_variant == "ring";
    const float rS = 0.5f * float(m_size) * 1.25f;                  // the sphere at its biggest
    P3 lo{ -1, 0, 0 }, hi{ 1, hMax, zLen };                          // the space the style can fill
    if (m_style == "bars" && !ring) {
        const int rws = depthRows();
        const float stp = 2.0f / qMax(1, int(m_cols.size()));
        hi.z = !m_3d ? 0 : (rws > 1 ? rws * stp * float(qMax(0.3, m_depth)) : 0.3f);
    }
    if (ring) {
        if (m_3d) { lo = P3{ -0.85f, 0, -0.85f }; hi = P3{ 0.85f, hMax, 0.85f }; }   // rows stay inside this (the rings shrink)
        else { const float r = 0.34f + hMax * 0.6f * 1.1f; lo = P3{ -r, -r, 0 }; hi = P3{ r, r, 0 }; }
    }
    if (m_style == "sphere") {
        const float r = m_3d ? rS : rS * 1.1f;
        lo = P3{ -r, -r, m_3d ? -r : 0 }; hi = P3{ r, r, m_3d ? r : 0 };
    }
    m_cx = (lo.x + hi.x) / 2; m_cy = (lo.y + hi.y) / 2; m_cz = (lo.z + hi.z) / 2;
    if (!m_3d) m_cz = 0;
    m_zFar = std::max(1.0f, std::max(hi.x - lo.x, hi.z - lo.z) / 2 + 0.5f);
    if (m_3d) {
        m_dist = 3.2f;
        const float yaw = float(qDegreesToRadians(m_yaw + (m_style == "sphere" ? 0 : m_turn)));
        const float pitch = float(qDegreesToRadians(m_pitch));
        m_cosY = std::cos(yaw); m_sinY = std::sin(yaw); m_cosP = std::cos(pitch); m_sinP = std::sin(pitch);
    }
    // fit that space (seen from this angle) into the widget, then zoom and pulse; the same every frame, so the
    // picture moves with the music but the view stays put. A turning view uses its widest angle.
    m_scale = 1; m_ox = 0; m_oy = 0;
    float x0 = 1e9f, x1 = -1e9f, y0 = 1e9f, y1 = -1e9f;
    const float turnStep = (m_3d && m_spin != 0) ? 45.0f : 0;
    const float baseYaw = float(m_yaw + (m_style == "sphere" ? 0 : m_turn));
    for (int a = 0; a < (turnStep > 0 ? 8 : 1); ++a) {
        if (turnStep > 0) {
            const float yy = float(qDegreesToRadians(baseYaw + a * turnStep));
            m_cosY = std::cos(yy); m_sinY = std::sin(yy);
        }
        for (int i = 0; i < 8; ++i) {
            const P3 c{ i & 1 ? hi.x : lo.x, i & 2 ? hi.y : lo.y, i & 4 ? hi.z : lo.z };
            float d;
            const QPointF q = project(c, &d);
            x0 = std::min(x0, float(q.x()) - w / 2); x1 = std::max(x1, float(q.x()) - w / 2);
            y0 = std::min(y0, float(q.y()) - h / 2); y1 = std::max(y1, float(q.y()) - h / 2);
        }
    }
    if (turnStep > 0) {
        const float yy = float(qDegreesToRadians(baseYaw));
        m_cosY = std::cos(yy); m_sinY = std::sin(yy);
    }
    const float fit = std::min(w * 0.92f / std::max(1e-3f, x1 - x0), h * 0.9f / std::max(1e-3f, y1 - y0));
    m_scale = fit * float(m_zoom) * pulse;
    m_ox = -(x0 + x1) / 2 * m_scale;
    m_oy = -(y0 + y1) / 2 * m_scale;
    if (m_style == "lines") buildLines();
    else if (m_style == "terrain") buildTerrain();
    else if (m_style == "sphere") buildSphere();
    else buildBars();
    std::stable_sort(m_prims.begin(), m_prims.end(), [](const Prim &a, const Prim &b) { return a.depth > b.depth; });
}

// ---------------------------------------------------------------- to the screen
QSGNode *VisualiserItem::updatePaintNode(QSGNode *old, UpdatePaintNodeData *)
{
    // Qt's software renderer (no graphics driver) can't draw coloured triangles: draw a picture instead
    if (window() && window()->rendererInterface()->graphicsApi() == QSGRendererInterface::Software)
        return paintSoftware(old);
    auto *node = static_cast<QSGGeometryNode *>(old);
    if (!node) {
        node = new QSGGeometryNode;
        auto *geo = new QSGGeometry(QSGGeometry::defaultAttributes_ColoredPoint2D(), 0);
        geo->setDrawingMode(QSGGeometry::DrawTriangles);
        node->setGeometry(geo);
        node->setFlag(QSGNode::OwnsGeometry);
        node->setMaterial(new QSGVertexColorMaterial);
        node->setFlag(QSGNode::OwnsMaterial);
    }
    const float glow = clampf(float(m_glow) * (0.45f + 0.55f * float(m_glowNow)), 0, 1);
    const bool soft = m_aa;
    // a line: a solid middle and (smooth edges) a 1 px strip each side fading out; the glow fades from the
    // middle out to 2.4 x the width each side
    const int perLine = (soft ? 18 : 6) + (glow > 0.02f ? 12 : 0);
    int verts = 0;
    for (const Prim &p : m_prims)
        verts += p.line ? perLine : 3 * std::max(0, int(p.pts.size()) - 2);
    QSGGeometry *geo = node->geometry();
    geo->allocate(verts);
    auto *v = geo->vertexDataAsColoredPoint2D();
    int k = 0;
    auto put = [&](const QPointF &p, const QColor &c, float alpha) {
        const float a = clampf(float(c.alphaF()) * alpha, 0, 1);
        v[k++].set(float(p.x()), float(p.y()), uchar(c.red() * a), uchar(c.green() * a), uchar(c.blue() * a), uchar(255 * a));
    };
    // a strip along a..b between offsets o0 and o1 from the middle (in units of the normal), alpha f0 -> f1
    auto strip = [&](const QPointF &a, const QPointF &b, const QPointF &nrm, float o0, float o1,
                     const QColor &ca, const QColor &cb, float f0, float f1) {
        put(a + nrm * o0, ca, f0); put(a + nrm * o1, ca, f1); put(b + nrm * o0, cb, f0);
        put(b + nrm * o0, cb, f0); put(a + nrm * o1, ca, f1); put(b + nrm * o1, cb, f1);
    };
    for (const Prim &p : m_prims) {
        if (p.line) {
            QPointF a = p.pts[0], b = p.pts[1], d = b - a;
            const float len = std::sqrt(float(d.x() * d.x() + d.y() * d.y()));
            const QPointF dir = len > 1e-3f ? d / len : QPointF(1, 0);
            const QPointF nrm(-dir.y(), dir.x());
            const float hw = std::max(0.35f, p.width / 2);
            const QPointF ext = dir * (len > 1e-3f ? hw * 0.5f : hw);     // a dot is a square
            a -= ext; b += ext;
            if (glow > 0.02f) {
                const float gw = hw * 2.4f + 1.5f;
                strip(a, b, nrm, 0, gw, p.cols[0], p.cols[1], glow * 0.3f, 0);
                strip(a, b, nrm, 0, -gw, p.cols[0], p.cols[1], glow * 0.3f, 0);
            }
            if (soft) {
                const float in = std::max(0.0f, hw - 0.5f), out = hw + 0.5f;
                const float thin = hw < 0.5f ? hw * 2 : 1.0f;            // a hairline: fainter, not wider
                strip(a, b, nrm, -in, in, p.cols[0], p.cols[1], thin, thin);
                strip(a, b, nrm, in, out, p.cols[0], p.cols[1], thin, 0);
                strip(a, b, nrm, -in, -out, p.cols[0], p.cols[1], thin, 0);
            } else {
                strip(a, b, nrm, -hw, hw, p.cols[0], p.cols[1], 1, 1);
            }
        } else {
            for (int i = 1; i + 1 < p.pts.size(); ++i) {
                put(p.pts[0], p.cols[0], 1); put(p.pts[i], p.cols[i], 1); put(p.pts[i + 1], p.cols[i + 1], 1);
            }
        }
    }
    Q_ASSERT(k == verts);
    node->markDirty(QSGNode::DirtyGeometry);
    return node;
}

// the same drawing with QPainter into a picture, for Qt's software renderer
QSGNode *VisualiserItem::paintSoftware(QSGNode *old)
{
    auto *node = static_cast<QSGImageNode *>(old);
    if (!node)
        node = window()->createImageNode();
    const qreal dpr = window()->effectiveDevicePixelRatio();
    QImage img(QSize(qMax(1, int(width() * dpr)), qMax(1, int(height() * dpr))), QImage::Format_ARGB32_Premultiplied);
    img.fill(Qt::transparent);
    {
        QPainter p(&img);
        p.setRenderHint(QPainter::Antialiasing);
        p.scale(dpr, dpr);
        const float glow = clampf(float(m_glow) * (0.45f + 0.55f * float(m_glowNow)), 0, 1);
        for (const Prim &pr : m_prims) {
            if (pr.line) {
                QLinearGradient g(pr.pts[0], pr.pts[1]);
                g.setColorAt(0, pr.cols[0]); g.setColorAt(1, pr.cols[1]);
                if (glow > 0.02f) {
                    QColor a = pr.cols[0]; a.setAlphaF(a.alphaF() * glow * 0.28f);
                    p.setPen(QPen(a, pr.width * 3.8f, Qt::SolidLine, Qt::RoundCap));
                    p.drawLine(pr.pts[0], pr.pts[1]);
                }
                p.setPen(QPen(QBrush(g), qMax(0.5f, pr.width), Qt::SolidLine, pr.pts[0] == pr.pts[1] ? Qt::SquareCap : Qt::RoundCap));
                p.drawLine(pr.pts[0], pr.pts[1]);
            } else {
                QPolygonF poly(pr.pts);
                const QPointF a = pr.pts.first(), b = pr.pts.size() > 2 ? pr.pts[pr.pts.size() / 2] : pr.pts.last();
                QLinearGradient g(a, b);
                g.setColorAt(0, pr.cols.first()); g.setColorAt(1, pr.cols[pr.cols.size() / 2]);
                p.setPen(Qt::NoPen);
                p.setBrush(QBrush(g));
                p.drawPolygon(poly);
            }
        }
    }
    node->setTexture(window()->createTextureFromImage(img));
    node->setOwnsTexture(true);
    node->setRect(boundingRect());
    return node;
}
