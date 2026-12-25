#include "carmesh.h"

#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QMetaObject>
#include <QVector3D>
#include <QtMath>
#include <cstring>

namespace {

struct Built {
    QByteArray vertices, indices;
    QVector3D lo, hi;
    bool lines = false;
    bool ok = false;
};

QHash<QString, Built> &cache()
{
    static QHash<QString, Built> c;
    return c;
}

// the file as it is: float32 position + normal per vertex, uint32 triangle indices
bool readPart(const QString &part, QByteArray &verts, QByteArray &idx, quint32 &nv, quint32 &ni)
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
    if (all.size() != 8 + qint64(nv) * stride + qint64(ni) * 4 || ni % 3) {
        qWarning("CarMesh: '%s' is damaged", qPrintable(part));
        return false;
    }
    verts = all.mid(8, nv * stride);
    idx = all.mid(8 + nv * stride);
    return true;
}

Built buildPart(const QString &part, int style, qreal crease)
{
    Built b;
    QByteArray verts, idx;
    quint32 nv = 0, ni = 0;
    if (!readPart(part, verts, idx, nv, ni))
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
        b.vertices = verts;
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
    const QString key = m_part + QLatin1Char('|') + QString::number(m_style) + QLatin1Char('|') + QString::number(m_style == 1 ? m_crease : 0);
    auto &c = cache();
    auto it = c.find(key);
    if (it == c.end())
        it = c.insert(key, buildPart(m_part, m_style, m_crease));
    const Built &b = *it;
    clear();
    if (!b.ok) {
        emptyLayout(this);
        update();
        return;
    }
    const int stride = 6 * sizeof(float);
    if (m_placed) {                                   // laid along the road: move and bend every point (see carmesh.h)
        QByteArray v = b.vertices;
        float *p = reinterpret_cast<float *>(v.data());
        const int n = v.size() / stride;
        QVector3D lo(1e9f, 1e9f, 1e9f), hi(-1e9f, -1e9f, -1e9f);
        const float sx = m_mirrorX ? -1.f : 1.f;
        for (int i = 0; i < n; ++i) {
            float *q = p + i * 6;
            const float z = float(m_originZ) + q[2];
            const float x = float(m_originX) + sx * q[0] + (z > 0 ? float(m_bend) * z * z : 0.f);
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
    addAttribute(QQuick3DGeometry::Attribute::IndexSemantic, 0, QQuick3DGeometry::Attribute::U32Type);
    setBounds(b.lo, b.hi);
    update();
}
