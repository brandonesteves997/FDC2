#pragma once
// One part of the solid Z4 (car3d/<part>.bin, made by tools/blender/glb_to_car_mesh.py) as Qt Quick 3D geometry.
#include <QtQuick3D/QQuick3DGeometry>

class CarMesh : public QQuick3DGeometry
{
    Q_OBJECT
    Q_PROPERTY(QString part READ part WRITE setPart NOTIFY partChanged)
public:
    QString part() const { return m_part; }
    void setPart(const QString &part);
signals:
    void partChanged();
private:
    QString m_part;
};
