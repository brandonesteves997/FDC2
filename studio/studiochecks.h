// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// S3: the standards checks of the FDC2 Studio (spec "Standards checks" and "Automotive UI/UX standards").
// Exposed to QML as "Checks".
//
// Two kinds of check:
// - from the theme file alone (ThemePackage::standardsIssues, shared with the Head Unit code): required items,
//   warning lamps and speed never covered;
// - on the rendered screen: the real head-unit screen is drawn (day, then night), every piece of text on it is
//   found and measured where it really lands: its cap height in mm, turned into an angle at the driver's eye with
//   the screen profile's viewing distance (ISO 15008 levels), and its contrast against the pixels actually behind
//   it (so image fills, glows and tints count). Warning lamp symbols get the same size check. Night glare looks for
//   large bright areas in the night picture. Touch targets are measured for the Test Drive overlay.
// A full run (QML drives it: day picture, night picture, then finish()) is remembered with the theme it was made
// for; Export refuses while the last run has a "block" or the theme has changed since.

#include <QObject>
#include <QVariantList>
#include <QVariantMap>

#include "themepackage.h"

class QQuickItem;
class StudioBackend;

class StudioChecks : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList results READ results NOTIFY changed)       // [{ level, check, text, item }], blocks first
    Q_PROPERTY(int blocks READ blocks NOTIFY changed)
    Q_PROPERTY(int warns READ warns NOTIFY changed)
    Q_PROPERTY(bool fresh READ fresh NOTIFY changed)                   // the last full run is for the theme as it is now
    Q_PROPERTY(bool hasRun READ hasRun NOTIFY changed)
    Q_PROPERTY(QString checkedAt READ checkedAt NOTIFY changed)
    Q_PROPERTY(QVariantMap limits READ limits CONSTANT)                // the numbers the checks use (for the HELP tab)

public:
    explicit StudioChecks(StudioBackend &studio, QObject *parent = nullptr);

    QVariantList results() const { return m_results; }
    int blocks() const;
    int warns() const;
    bool fresh() const;
    bool hasRun() const { return m_hasRun; }
    QString checkedAt() const { return m_checkedAt; }
    QVariantMap limits() const;

    // a full run: begin(), measure() for the day picture and for the night picture, then finish()
    Q_INVOKABLE void begin();
    Q_INVOKABLE void measure(QQuickItem *screen, const QVariant &image, bool night, double pxPerMm, double viewingMm);
    Q_INVOKABLE void finish();
    // touch targets on a head-unit screen: [{ x, y, w, h (screen pixels), mm, ok, menu }]
    Q_INVOKABLE QVariantList touchTargets(QQuickItem *screen, double pxPerMm) const;

    // Export: true when the last full run is for this theme and found nothing that blocks; else *why says what to do
    bool passedFor(const ThemeDoc &doc, QString *why) const;

    // cap height in mm for an angle (arc minutes) at a viewing distance (mm)
    static double capMm(double arcMinutes, double viewingMm);

signals:
    void changed();

private:
    StudioBackend &m_studio;
    QVariantList m_rendered;            // issues from the pictures of this run
    QVariantList m_results;
    ThemeDoc m_checkedDoc;
    bool m_hasRun = false;
    bool m_stale = true;                // the theme changed after the last run (cheap flag for the window)
    QString m_checkedAt;
};
