// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "carmesh.h"

#include <QFile>
#include <QDateTime>
#include <QFileInfo>
#include <QHash>
#include <QMetaObject>
#include <QQuaternion>
#include <QVector3D>
#include <QtMath>
#include <cstring>

namespace {

struct Built {
    QByteArray vertices, indices;
    QVector3D lo, hi;
    bool lines = false;
    bool painted = false;                 // a colour per point (painted in Blender), after the normal: four more floats a point
    bool mapped = false;                  // where on its picture each point sits, last: two more floats a point
    int floats() const { return 6 + (painted ? 4 : 0) + (mapped ? 2 : 0); }
    bool ok = false;
};

QHash<QString, Built> &cache()
{
    static QHash<QString, Built> c;
    return c;
}

// the file as it is: float32 position + normal per vertex, uint32 triangle indices, then (a painted part) four bytes of colour per vertex,
// then (a part with a picture) two float32 per vertex: where on the picture it sits
bool readPart(const QString &part, QByteArray &verts, QByteArray &idx, QByteArray &paint, QByteArray &maps, quint32 &nv, quint32 &ni)
{
    // a whole path (/data/... or, on Windows, C:/...), else the name of a built-in part
    QFile f(QFileInfo(part).isAbsolute() ? part : QStringLiteral(":/fdc2car/car3d/%1.bin").arg(part));
    if (!f.open(QIODevice::ReadOnly)) {
        qWarning("CarMesh: no part '%s'", qPrintable(part));
        return false;
    }
    const QByteArray all = f.readAll();
    if (all.size() < 8)
        return false;
    std::memcpy(&nv, all.constData(), 4);
    std::memcpy(&ni, all.constData() + 4, 4);
    const qint64 stride = 6 * sizeof(float);
    const qint64 plain = 8 + qint64(nv) * stride + qint64(ni) * 4;
    const qint64 more = all.size() - plain, n = qint64(nv);
    if ((more != 0 && more != n * 4 && more != n * 8 && more != n * 12) || ni % 3) {
        qWarning("CarMesh: '%s' is damaged", qPrintable(part));
        return false;
    }
    verts = all.mid(8, nv * stride);
    idx = all.mid(8 + nv * stride, qint64(ni) * 4);
    const bool painted = more == n * 4 || more == n * 12;
    paint = painted ? all.mid(plain, n * 4) : QByteArray();
    maps = more >= n * 8 ? all.mid(plain + (painted ? n * 4 : 0)) : QByteArray();
    return true;
}

Built buildPart(const QString &part, int style, qreal crease)
{
    Built b;
    QByteArray verts, idx, paint, maps;
    quint32 nv = 0, ni = 0;
    if (!readPart(part, verts, idx, paint, maps, nv, ni))
        return b;
    const float *V = reinterpret_cast<const float *>(verts.constData());
    const quint32 *I = reinterpret_cast<const quint32 *>(idx.constData());
    auto pos = [&](quint32 i) { return QVector3D(V[i * 6], V[i * 6 + 1], V[i * 6 + 2]); };

    b.lo = QVector3D(1e9f, 1e9f, 1e9f);
    b.hi = QVector3D(-1e9f, -1e9f, -1e9f);
    for (quint32 i = 0; i < nv; ++i) {
        const QVector3D p = pos(i);
        for (int k = 0; k < 3; ++k) {
            b.lo[k] = qMin(b.lo[k], p[k]);
            b.hi[k] = qMax(b.hi[k], p[k]);
        }
    }
    if (style == 0) {
        b.painted = !paint.isEmpty();
        b.mapped = !maps.isEmpty();
        if (!b.painted && !b.mapped) {
            b.vertices = verts;
        } else {
            const int each = b.floats();
            b.vertices.resize(qsizetype(nv) * each * qsizetype(sizeof(float)));
            float *o = reinterpret_cast<float *>(b.vertices.data());
            const uchar *c = reinterpret_cast<const uchar *>(paint.constData());
            const float *m = reinterpret_cast<const float *>(maps.constData());
            for (quint32 i = 0; i < nv; ++i, o += each) {
                std::memcpy(o, V + i * 6, 6 * sizeof(float));
                if (b.painted) for (int k = 0; k < 4; ++k) o[6 + k] = c[i * 4 + k] / 255.f;
                if (b.mapped) std::memcpy(o + each - 2, m + i * 2, 2 * sizeof(float));
            }
        }
        b.indices = idx;
        b.ok = true;
        return b;
    }

    // weld: the same point split into several vertices (one per face, for its normal) becomes one
    QHash<quint64, quint32> weldMap;
    QVector<quint32> weld(nv);
    QVector<QVector3D> points;
    auto keyOf = [](const QVector3D &p) {
        auto q = [](float x) { return quint64(qint64(qRound64(double(x) * 10000.0)) & 0x1FFFFF); };   // 0.1 mm, 21 bits each
        return (q(p.x()) << 42) | (q(p.y()) << 21) | q(p.z());
    };
    for (quint32 i = 0; i < nv; ++i) {
        const QVector3D p = pos(i);
        const quint64 k = keyOf(p);
        auto it = weldMap.constFind(k);
        if (it == weldMap.constEnd()) {
            it = weldMap.insert(k, quint32(points.size()));
            points << p;
        }
        weld[i] = *it;
    }

    // every edge and the faces on each side of it
    const quint32 nf = ni / 3;
    QVector<QVector3D> faceN(nf);
    QHash<quint64, QVector<quint32>> edges;
    for (quint32 f = 0; f < nf; ++f) {
        const quint32 a = weld[I[f * 3]], c1 = weld[I[f * 3 + 1]], c2 = weld[I[f * 3 + 2]];
        faceN[f] = QVector3D::crossProduct(points[c1] - points[a], points[c2] - points[a]).normalized();
        const quint32 t[3] = { a, c1, c2 };
        for (int e = 0; e < 3; ++e) {
            quint32 p = t[e], q = t[(e + 1) % 3];
            if (p == q)
                continue;
            if (p > q)
                std::swap(p, q);
            edges[(quint64(p) << 32) | q] << f;
        }
    }
    const float cosLimit = float(qCos(qDegreesToRadians(qBound<qreal>(0, crease, 180))));
    QVector<quint32> lineIdx;
    for (auto it = edges.constBegin(); it != edges.constEnd(); ++it) {
        bool keep = style == 2;
        if (!keep) {
            const QVector<quint32> &fs = it.value();
            if (fs.size() != 2)
                keep = true;                                      // an open edge, or where three faces meet
            else if (!faceN[fs[0]].isNull() && !faceN[fs[1]].isNull())
                keep = QVector3D::dotProduct(faceN[fs[0]], faceN[fs[1]]) < cosLimit;
        }
        if (keep)
            lineIdx << quint32(it.key() >> 32) << quint32(it.key() & 0xFFFFFFFFu);
    }

    // lines: position and an upward normal, so a lit material still shows them
    b.vertices.resize(points.size() * 6 * int(sizeof(float)));
    float *out = reinterpret_cast<float *>(b.vertices.data());
    for (int i = 0; i < points.size(); ++i) {
        out[i * 6] = points[i].x(); out[i * 6 + 1] = points[i].y(); out[i * 6 + 2] = points[i].z();
        out[i * 6 + 3] = 0; out[i * 6 + 4] = 1; out[i * 6 + 5] = 0;
    }
    b.indices = QByteArray(reinterpret_cast<const char *>(lineIdx.constData()), lineIdx.size() * int(sizeof(quint32)));
    b.lines = true;
    b.ok = !lineIdx.isEmpty();
    return b;
}

} // namespace

// Qt 6.4 crashes on a geometry with no layout ("0 is an invalid stride"), so an empty part still has one
static void emptyLayout(QQuick3DGeometry *g)
{
    g->setStride(6 * sizeof(float));
    g->setPrimitiveType(QQuick3DGeometry::PrimitiveType::Triangles);
    g->addAttribute(QQuick3DGeometry::Attribute::PositionSemantic, 0, QQuick3DGeometry::Attribute::F32Type);
    g->addAttribute(QQuick3DGeometry::Attribute::NormalSemantic, 3 * sizeof(float), QQuick3DGeometry::Attribute::F32Type);
}

CarMesh::CarMesh(QQuick3DObject *parent) : QQuick3DGeometry(parent)
{
    emptyLayout(this);
}

void CarMesh::setPart(const QString &part)
{
    if (part == m_part)
        return;
    m_part = part;
    emit partChanged();
    scheduleBuild();
}

void CarMesh::setStyle(int style)
{
    style = qBound(0, style, 2);
    if (style == m_style)
        return;
    m_style = style;
    emit styleChanged();
    scheduleBuild();
}

void CarMesh::setCrease(qreal degrees)
{
    if (qFuzzyCompare(degrees, m_crease))
        return;
    m_crease = degrees;
    emit creaseChanged();
    if (m_style == 1)
        scheduleBuild();
}

// part, style and crease are usually set together: build once, after they are all in
void CarMesh::scheduleBuild()
{
    if (m_pending)
        return;
    m_pending = true;
    QMetaObject::invokeMethod(this, [this] { m_pending = false; build(); }, Qt::QueuedConnection);
}

void CarMesh::build()
{
    if (m_part.isEmpty())
        return;
    // the file's own time is part of the key, so a model that was changed (the Model editor, or copied in again) shows at once
    m_key = m_part + QLatin1Char('|') + QString::number(QFileInfo(m_part).lastModified().toMSecsSinceEpoch()) + QLatin1Char('|') + QString::number(m_style) + QLatin1Char('|') + QString::number(m_style == 1 ? m_crease : 0);
    auto &c = cache();
    auto it = c.find(m_key);
    if (it == c.end()) {
        for (auto old = c.begin(); old != c.end();)          // an older version of the same file is not kept
            old = old.key().startsWith(m_part + QLatin1Char('|')) && old.key().section('|', -3, -3) != m_key.section('|', -3, -3) ? c.erase(old) : std::next(old);
        it = c.insert(m_key, buildPart(m_part, m_style, m_crease));
    }
    const Built &b = *it;
    clear();
    if (!b.ok) {
        emptyLayout(this);
        update();
        return;
    }
    const int floats = b.floats();
    const int stride = floats * int(sizeof(float));
    m_bendReady = !m_placed;
    if (m_placed) {                                   // laid along the road: move and bend every point (see carmesh.h)
        QByteArray v = b.vertices;
        float *p = reinterpret_cast<float *>(v.data());
        const int n = v.size() / stride;
        QVector3D lo(1e9f, 1e9f, 1e9f), hi(-1e9f, -1e9f, -1e9f);
        const float sx = m_mirrorX ? -1.f : 1.f;
        for (int i = 0; i < n; ++i) {
            float *q = p + i * floats;
            const float z = float(m_originZ) + q[2];
            const float x = float(m_originX) + sx * q[0] + ((m_bendBack ? z < 0 : z > 0) ? float(m_bend) * z * z : 0.f);
            q[0] = x; q[2] = z; q[3] *= sx;
            const QVector3D pt(q[0], q[1], q[2]);
            for (int k = 0; k < 3; ++k) { lo[k] = qMin(lo[k], pt[k]); hi[k] = qMax(hi[k], pt[k]); }
        }
        setVertexData(v);
        setIndexData(b.indices);
        setStride(stride);
        setPrimitiveType(b.lines ? QQuick3DGeometry::PrimitiveType::Lines : QQuick3DGeometry::PrimitiveType::Triangles);
        addAttribute(QQuick3DGeometry::Attribute::PositionSemantic, 0, QQuick3DGeometry::Attribute::F32Type);
        addAttribute(QQuick3DGeometry::Attribute::NormalSemantic, 3 * sizeof(float), QQuick3DGeometry::Attribute::F32Type);
        if (b.painted)
            addAttribute(QQuick3DGeometry::Attribute::ColorSemantic, 6 * sizeof(float), QQuick3DGeometry::Attribute::F32Type);
        if (b.mapped)
            addAttribute(QQuick3DGeometry::Attribute::TexCoordSemantic, (floats - 2) * int(sizeof(float)), QQuick3DGeometry::Attribute::F32Type);
        addAttribute(QQuick3DGeometry::Attribute::IndexSemantic, 0, QQuick3DGeometry::Attribute::U32Type);
        setBounds(lo, hi);
        update();
        return;
    }
    setVertexData(b.vertices);
    setIndexData(b.indices);
    setStride(stride);
    setPrimitiveType(b.lines ? QQuick3DGeometry::PrimitiveType::Lines : QQuick3DGeometry::PrimitiveType::Triangles);
    addAttribute(QQuick3DGeometry::Attribute::PositionSemantic, 0, QQuick3DGeometry::Attribute::F32Type);
    addAttribute(QQuick3DGeometry::Attribute::NormalSemantic, 3 * sizeof(float), QQuick3DGeometry::Attribute::F32Type);
    if (b.painted)
        addAttribute(QQuick3DGeometry::Attribute::ColorSemantic, 6 * sizeof(float), QQuick3DGeometry::Attribute::F32Type);
    if (b.mapped)
        addAttribute(QQuick3DGeometry::Attribute::TexCoordSemantic, (floats - 2) * int(sizeof(float)), QQuick3DGeometry::Attribute::F32Type);
    addAttribute(QQuick3DGeometry::Attribute::IndexSemantic, 0, QQuick3DGeometry::Attribute::U32Type);
    setBounds(b.lo, b.hi);
    if (!m_spine.isEmpty())
        bendNow();
    update();
}

void CarMesh::setSpine(const QVariantList &s)
{
    if (s.isEmpty() && m_spine.isEmpty())
        return;
    m_spine = s;
    emit spineChanged();
    if (m_bendReady && !m_pending) {
        bendNow();
        update();
    }
}

// every point keeps its place across the part and is carried to where the spine is now at its distance along the part
void CarMesh::bendNow()
{
    const int frames = int(m_spine.size() / 7);
    const auto it = cache().constFind(m_key);
    if (frames < 2 || it == cache().constEnd() || !it->ok)
        return;
    QVector<QVector3D> at(frames);
    QVector<QQuaternion> turn(frames);
    for (int i = 0; i < frames; ++i) {
        float v[7];
        for (int k = 0; k < 7; ++k)
            v[k] = m_spine[i * 7 + k].toFloat();
        at[i] = QVector3D(v[0], v[1], v[2]);
        turn[i] = QQuaternion(v[3], v[4], v[5], v[6]);
        if (i && QQuaternion::dotProduct(turn[i], turn[i - 1]) < 0)
            turn[i] = -turn[i];
    }
    const int floats = it->floats();
    QByteArray out = it->vertices;
    float *q = reinterpret_cast<float *>(out.data());
    const int n = int(out.size() / (floats * qsizetype(sizeof(float))));
    const float len = qMax(0.001f, -it->lo.z());
    QVector3D lo(1e9f, 1e9f, 1e9f), hi(-1e9f, -1e9f, -1e9f);
    for (int i = 0; i < n; ++i, q += floats) {
        const float s = qBound(0.f, -q[2] / len, 1.f) * (frames - 1);
        const int a = qMin(int(s), frames - 2);
        const float f = s - a;
        const QQuaternion r = (turn[a] * (1 - f) + turn[a + 1] * f).normalized();
        const QVector3D p = at[a] * (1 - f) + at[a + 1] * f + r.rotatedVector(QVector3D(q[0], q[1], qMax(0.f, q[2])));
        const QVector3D m = r.rotatedVector(QVector3D(q[3], q[4], q[5]));
        for (int k = 0; k < 3; ++k) {
            q[k] = p[k];
            q[3 + k] = m[k];
            lo[k] = qMin(lo[k], p[k]);
            hi[k] = qMax(hi[k], p[k]);
        }
    }
    setVertexData(out);
    setBounds(lo, hi);
}
