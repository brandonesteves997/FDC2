// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// The album cover of what is playing (MediaState), cropped to fill its box with round corners. blurred: the soft version, for
// behind the player. Nothing to show: a plain tile with a note on it.
#include <QColor>
#include <QPointer>
#include <QQuickPaintedItem>
#include "mediastate.h"

class CoverItem : public QQuickPaintedItem
{
    Q_OBJECT
    Q_PROPERTY(QObject *music READ music WRITE setMusic NOTIFY changed)
    Q_PROPERTY(qreal corner MEMBER m_corner NOTIFY changed)          // in pixels
    Q_PROPERTY(bool blurred MEMBER m_blurred NOTIFY changed)
    Q_PROPERTY(QColor emptyColour MEMBER m_empty NOTIFY changed)
    Q_PROPERTY(QColor noteColour MEMBER m_note NOTIFY changed)
public:
    explicit CoverItem(QQuickItem *parent = nullptr);
    QObject *music() const { return m_music; }
    void setMusic(QObject *o);
    void paint(QPainter *p) override;
signals:
    void changed();
private:
    QPointer<MediaState> m_music;
    qreal m_corner = 0;
    bool m_blurred = false;
    QColor m_empty = Qt::black, m_note = Qt::gray;
};
