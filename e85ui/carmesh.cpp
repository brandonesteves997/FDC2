#include "carmesh.h"

#include <QFile>
#include <QVector3D>
#include <cstring>

void CarMesh::setPart(const QString &part)
{
    if (part == m_part)
        return;
    m_part = part;
    emit partChanged();

    // a full path is a part from a models folder; a bare name is built in
    QFile f(part.startsWith('/') ? part : QStringLiteral(":/e85car/car3d/%1.bin").arg(part));
    if (!f.open(QIODevice::ReadOnly)) {
        qWarning("CarMesh: no part '%s'", qPrintable(part));
        return;
    }
    const QByteArray all = f.readAll();
    if (all.size() < 8)
        return;
    quint32 nv = 0, ni = 0;
    std::memcpy(&nv, all.constData(), 4);
    std::memcpy(&ni, all.constData() + 4, 4);
    const int stride = 6 * sizeof(float);
    if (all.size() != 8 + qint64(nv) * stride + qint64(ni) * 4) {
        qWarning("CarMesh: '%s' is damaged", qPrintable(part));
        return;
    }

    QVector3D lo(1e9f, 1e9f, 1e9f), hi(-1e9f, -1e9f, -1e9f);
    for (quint32 i = 0; i < nv; ++i) {
        float p[3];
        std::memcpy(p, all.constData() + 8 + qint64(i) * stride, sizeof p);
        for (int k = 0; k < 3; ++k) {
            lo[k] = qMin(lo[k], p[k]);
            hi[k] = qMax(hi[k], p[k]);
        }
    }

    clear();
    setVertexData(all.mid(8, nv * stride));
    setIndexData(all.mid(8 + nv * stride));
    setStride(stride);
    setPrimitiveType(QQuick3DGeometry::PrimitiveType::Triangles);
    addAttribute(QQuick3DGeometry::Attribute::PositionSemantic, 0, QQuick3DGeometry::Attribute::F32Type);
    addAttribute(QQuick3DGeometry::Attribute::NormalSemantic, 3 * sizeof(float), QQuick3DGeometry::Attribute::F32Type);
    addAttribute(QQuick3DGeometry::Attribute::IndexSemantic, 0, QQuick3DGeometry::Attribute::U32Type);
    setBounds(lo, hi);
    update();
}
