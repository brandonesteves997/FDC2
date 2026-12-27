// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// One part of a 3D scene item (models/<kind>/<item>/<part>.bin, made by tools/blender/glb_to_car_mesh.py) as Qt Quick 3D
// geometry, drawn one of three ways:
//   style 0 Solid    the triangles, lit
//   style 1 Outline  lines along creases (where the surface bends by more than "crease" degrees) and open edges
//   style 2 Mesh     lines along every triangle edge
// Built results are kept, so a prop repeated along the road is read and built only once.
#include <QtQuick3D/QQuick3DGeometry>

class CarMesh : public QQuick3DGeometry
{
    Q_OBJECT
    Q_PROPERTY(QString part READ part WRITE setPart NOTIFY partChanged)
    Q_PROPERTY(int style READ style WRITE setStyle NOTIFY styleChanged)
    Q_PROPERTY(qreal crease READ crease WRITE setCrease NOTIFY creaseChanged)
    // Scenery laid along the road (placed = true): each point is moved to originX + x (mirrored if mirrorX),
    // originZ + z, and then sideways by the road's bend at that distance (bend * z * z ahead of the model, 0 behind it).
    // Bending every point, not turning whole pieces, keeps neighbouring pieces joined round a curve.
    Q_PROPERTY(bool placed MEMBER m_placed WRITE setPlaced NOTIFY placeChanged)
    Q_PROPERTY(qreal originX MEMBER m_originX WRITE setOriginX NOTIFY placeChanged)
    Q_PROPERTY(qreal originZ MEMBER m_originZ WRITE setOriginZ NOTIFY placeChanged)
    Q_PROPERTY(bool mirrorX MEMBER m_mirrorX WRITE setMirrorX NOTIFY placeChanged)
    Q_PROPERTY(qreal bend MEMBER m_bend WRITE setBend NOTIFY placeChanged)
    Q_PROPERTY(bool bendBack MEMBER m_bendBack WRITE setBendBack NOTIFY placeChanged)     // the road runs away behind the model instead of ahead
    // A bending part (a tongue, a tail, a scarf): modelled straight, running backwards (-z) from its root. spine is where the
    // middle line goes now: frames evenly spaced from root to tip, seven numbers each: x y z and a turn (quaternion w x y z).
    Q_PROPERTY(QVariantList spine READ spine WRITE setSpine NOTIFY spineChanged)
public:
    explicit CarMesh(QQuick3DObject *parent = nullptr);
    QString part() const { return m_part; }
    int style() const { return m_style; }
    qreal crease() const { return m_crease; }
    QVariantList spine() const { return m_spine; }
    void setSpine(const QVariantList &s);
    void setPart(const QString &part);
    void setStyle(int style);
    void setCrease(qreal degrees);
    void setPlaced(bool v) { if (v != m_placed) { m_placed = v; emit placeChanged(); scheduleBuild(); } }
    void setOriginX(qreal v) { if (!qFuzzyCompare(v + 1e6, m_originX + 1e6)) { m_originX = v; emit placeChanged(); if (m_placed) scheduleBuild(); } }
    void setOriginZ(qreal v) { if (!qFuzzyCompare(v + 1e6, m_originZ + 1e6)) { m_originZ = v; emit placeChanged(); if (m_placed) scheduleBuild(); } }
    void setMirrorX(bool v) { if (v != m_mirrorX) { m_mirrorX = v; emit placeChanged(); if (m_placed) scheduleBuild(); } }
    void setBendBack(bool v) { if (v != m_bendBack) { m_bendBack = v; emit placeChanged(); if (m_placed) scheduleBuild(); } }
    void setBend(qreal v) { if (!qFuzzyCompare(v + 1e6, m_bend + 1e6)) { m_bend = v; emit placeChanged(); if (m_placed) scheduleBuild(); } }
signals:
    void partChanged();
    void styleChanged();
    void creaseChanged();
    void placeChanged();
    void spineChanged();
private:
    void bendNow();
    void scheduleBuild();
    void build();
    QString m_part, m_key;
    int m_style = 0;
    qreal m_crease = 30;
    bool m_pending = false, m_bendReady = false;
    QVariantList m_spine;
    bool m_placed = false, m_mirrorX = false, m_bendBack = false;
    qreal m_originX = 0, m_originZ = 0, m_bend = 0;
};
