// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "coveritem.h"
#include <QPainter>
#include <QPainterPath>

CoverItem::CoverItem(QQuickItem *parent) : QQuickPaintedItem(parent)
{
    setAntialiasing(true);
    connect(this, &CoverItem::changed, this, [this] { update(); });
}

void CoverItem::setMusic(QObject *o)
{
    MediaState *m = qobject_cast<MediaState *>(o);
    if (m == m_music) return;
    if (m_music) disconnect(m_music, nullptr, this, nullptr);
    m_music = m;
    if (m) connect(m, &MediaState::coverChanged, this, [this] { update(); });
    emit changed();
}

void CoverItem::paint(QPainter *p)
{
    const QRectF b(0, 0, width(), height());
    if (b.width() < 2 || b.height() < 2) return;
    p->setRenderHints(QPainter::Antialiasing | QPainter::SmoothPixmapTransform);
    p->setPen(Qt::NoPen);
    QPainterPath shape;
    const qreal r = qBound(0.0, m_corner, qMin(b.width(), b.height()) / 2);
    shape.addRoundedRect(b, r, r);
    const QImage im = !m_music ? QImage() : m_blurred ? m_music->blurred() : m_music->cover();
    if (!im.isNull()) {                            // as a brush, so the round corners stay smooth
        const qreal k = qMax(b.width() / im.width(), b.height() / im.height());
        const QImage fit = k < 0.5 ? im.scaled(qRound(im.width() * k), qRound(im.height() * k), Qt::IgnoreAspectRatio, Qt::SmoothTransformation) : im;      // much smaller: scaled well first
        const qreal q = qMax(b.width() / fit.width(), b.height() / fit.height());
        QBrush br(fit);
        br.setTransform(QTransform().translate((b.width() - fit.width() * q) / 2, (b.height() - fit.height() * q) / 2).scale(q, q));
        p->fillPath(shape, br);
        return;
    }
    p->fillPath(shape, m_empty);
    if (m_blurred) return;
    const qreal u = qMin(b.width(), b.height());
    p->translate(b.center() - QPointF(u / 2, u / 2));
    p->setBrush(m_note);
    p->drawEllipse(QPointF(u * 0.37, u * 0.68), u * 0.085, u * 0.068);
    p->drawEllipse(QPointF(u * 0.62, u * 0.62), u * 0.085, u * 0.068);
    p->drawRect(QRectF(u * 0.42, u * 0.33, u * 0.035, u * 0.35));
    p->drawRect(QRectF(u * 0.67, u * 0.27, u * 0.035, u * 0.35));
    const QPointF beam[] = { { u * 0.42, u * 0.33 }, { u * 0.705, u * 0.27 }, { u * 0.705, u * 0.36 }, { u * 0.42, u * 0.42 } };
    p->drawPolygon(beam, 4);
}
