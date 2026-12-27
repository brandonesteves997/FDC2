// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// S3v: the music visualiser's drawing. One native item (fast on a head unit, needs no Qt Quick 3D): it reads the
// sound from Spectrum (AudioSpectrum) each frame and draws one of four styles, flat (2D, facing you) or in 3D
// through its own camera (turn, tilt, zoom, depth), with far parts fading like fog.
//   bars     variant flat | blocks | ring        a row of bars (3D: boxes on a floor; ring: round a circle)
//   lines    variant wave | stacked              one wave, or many lines rolling back in time
//   terrain  variant wire | spiky                a landscape of the sound, newest at the front
//   sphere   variant wire | dots                 a ball that bulges with the sound
// Custom Hz bands (bands, a list of { on, from, to, act }) pick which sounds move what:
//   act "height"   the shape's heights follow that range only (spread across the bars)
//   act "move"     how fast it turns and rolls        act "glow"   how bright
//   act "pulse"    how much the whole thing grows with each beat
#include <QColor>
#include <QElapsedTimer>
#include <QPointer>
#include <QQuickItem>
#include <QVariantList>
#include <QVector>

class AudioSpectrum;

class VisualiserItem : public QQuickItem
{
    Q_OBJECT
    Q_PROPERTY(QObject *spectrum READ spectrum WRITE setSpectrum NOTIFY changed)
    Q_PROPERTY(QString style MEMBER m_style NOTIFY changed)
    Q_PROPERTY(QString variant MEMBER m_variant NOTIFY changed)
    Q_PROPERTY(bool threeD MEMBER m_3d NOTIFY changed)
    Q_PROPERTY(int count MEMBER m_count NOTIFY changed)              // bars / points across
    Q_PROPERTY(int rows MEMBER m_rows NOTIFY changed)                // rows in depth (lines, terrain; bars, rings and balls in 3D)
    Q_PROPERTY(QString rowMode MEMBER m_rowMode NOTIFY changed)      // bars, rings, balls: time | grid | echo (what the rows behind show)
    Q_PROPERTY(qreal effectSize MEMBER m_size NOTIFY changed)        // how tall things get
    Q_PROPERTY(qreal depth MEMBER m_depth NOTIFY changed)            // how deep the 3D is (and how far rows spread in 2D)
    Q_PROPERTY(qreal intensity MEMBER m_gain NOTIFY changed)
    Q_PROPERTY(qreal smoothing MEMBER m_smoothing NOTIFY changed)    // 0 snappy .. 0.95 slow
    Q_PROPERTY(qreal lineWidth MEMBER m_lineW NOTIFY changed)        // in pixels
    Q_PROPERTY(qreal gap MEMBER m_gap NOTIFY changed)                // between bars, 0 .. 0.9
    Q_PROPERTY(qreal yaw MEMBER m_yaw NOTIFY changed)                // camera turn, degrees
    Q_PROPERTY(qreal pitch MEMBER m_pitch NOTIFY changed)            // camera tilt, degrees (down onto it)
    Q_PROPERTY(qreal zoom MEMBER m_zoom NOTIFY changed)
    Q_PROPERTY(qreal spin MEMBER m_spin NOTIFY changed)              // turning by itself, degrees a second
    Q_PROPERTY(qreal fog MEMBER m_fog NOTIFY changed)                // far parts fade, 0 .. 1
    Q_PROPERTY(qreal glow MEMBER m_glow NOTIFY changed)              // a soft neon glow round the lines, 0 .. 1
    Q_PROPERTY(qreal speed MEMBER m_speed NOTIFY changed)            // how fast rows roll back
    Q_PROPERTY(bool idle MEMBER m_idle NOTIFY changed)               // a gentle motion when silent
    Q_PROPERTY(bool floor MEMBER m_floor NOTIFY changed)             // a grid under it (3D)
    Q_PROPERTY(bool mirror MEMBER m_mirror NOTIFY changed)           // bars and waves grow both ways from the middle
    Q_PROPERTY(bool hideBehind MEMBER m_hide NOTIFY changed)         // lines and faces hide what is behind them
    Q_PROPERTY(QString colourBy MEMBER m_colourBy NOTIFY changed)    // frequency | height | depth
    Q_PROPERTY(QColor colLow MEMBER m_cLow NOTIFY changed)
    Q_PROPERTY(QColor colMid MEMBER m_cMid NOTIFY changed)
    Q_PROPERTY(QColor colHigh MEMBER m_cHigh NOTIFY changed)
    Q_PROPERTY(QColor colFloor MEMBER m_cFloor NOTIFY changed)
    Q_PROPERTY(QColor colFill MEMBER m_cFill NOTIFY changed)         // what hides lines behind (stacked lines, spiky)
    Q_PROPERTY(QVariantList bands MEMBER m_bands NOTIFY changed)
    Q_PROPERTY(qreal glowLevel READ glowLevel NOTIFY frameDone)      // 0 .. 1, for the glow around it
    Q_PROPERTY(qreal pulseLevel READ pulseLevel NOTIFY frameDone)
    Q_PROPERTY(bool running MEMBER m_running NOTIFY changed)
    Q_PROPERTY(bool smoothEdges MEMBER m_aa NOTIFY changed)          // soft 1 px edges on the lines
public:
    explicit VisualiserItem(QQuickItem *parent = nullptr);
    QObject *spectrum() const;
    void setSpectrum(QObject *s);
    qreal glowLevel() const { return m_glowNow; }
    qreal pulseLevel() const { return m_pulseNow; }

signals:
    void changed();
    void frameDone();

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    QSGNode *paintSoftware(QSGNode *old);

private:
    struct Prim {                     // one thing to draw, sorted far to near
        float depth;
        bool line;                    // a line through pts, else a filled polygon (convex)
        QVector<QPointF> pts;
        QVector<QColor> cols;         // one per point
        float width;
    };
    struct P3 { float x, y, z; };
    void onFrame();
    void sample(qreal now, qreal dt);
    void build();
    QPointF project(const P3 &p, float *depth) const;
    QColor colourAt(float freq01, float h01, float depth01) const;
    float depth01(float d) const;
    void addLine(const QVector<P3> &pts, const QVector<float> &freq, const QVector<float> &h, float width);
    void addPoly(const QVector<P3> &pts, const QColor &c, float shade = 1.0f);
    void addPoly(const QVector<P3> &pts, const QVector<QColor> &cols);
    void addBox(const P3 *bottom, float height, const QColor &cBottom, const QColor &cTop);
    void addDot(const P3 &p, const QColor &c, float size);
    void addFillUnder(const QVector<P3> &pts);
    void buildBars();
    void buildLines();
    void buildTerrain();
    void buildSphere();
    void buildFloor(float halfW, float zNear, float zFar);
    qreal bandEnergy(const QString &act, bool *found) const;

    QPointer<AudioSpectrum> m_spec;
    QString m_style = "bars", m_variant = "blocks", m_colourBy = "frequency", m_rowMode = "time";
    bool m_aa = true, m_3d = true, m_idle = true, m_floor = true, m_mirror = false, m_hide = true, m_running = true;
    int m_count = 32, m_rows = 24;
    qreal m_size = 1, m_depth = 1, m_gain = 1, m_smoothing = 0.3, m_lineW = 2, m_gap = 0.25;
    qreal m_yaw = 25, m_pitch = 22, m_zoom = 1, m_spin = 0, m_fog = 0.5, m_speed = 1, m_glow = 0.5;
    QColor m_cLow = QColor("#00E5FF"), m_cMid = QColor("#7C4DFF"), m_cHigh = QColor("#FF2D95");
    QColor m_cFloor = QColor(0, 229, 255, 70), m_cFill = QColor(0, 0, 0, 230);
    QVariantList m_bands;

    QVector<float> m_cols;            // now, one per bar / point (0 .. ~1.3)
    QVector<QVector<float>> m_hist;   // newest first, m_rows of m_cols
    QVector<QVector<float>> m_grid;   // the frequency grid: row r, bar c = the (r * count + c)-th slice of the sound
    int depthRows() const;            // the rows a bars / ring / sphere style draws (1 in 2D)
    QVector<float> rowVals(int r, int rows) const;
    float rowFreq(int r, int c, int rows, int n) const;
    qreal m_scroll = 0, m_turn = 0, m_t = 0, m_quiet = 0, m_lastT = -1;
    qreal m_glowNow = 0, m_pulseNow = 0, m_moveNow = 0;
    QElapsedTimer m_clock;

    // the frame being built (screen space), and the camera for it
    QVector<Prim> m_prims;
    float m_cx = 0, m_cy = 0, m_cz = 0, m_scale = 1, m_dist = 4, m_cosY = 1, m_sinY = 0, m_cosP = 1, m_sinP = 0;
    float m_zFar = 1, m_ox = 0, m_oy = 0;
};
