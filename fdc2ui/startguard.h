// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// Keeps a theme that crashes the head unit from locking the driver out.
//
// The theme about to be shown is noted in <data>/starting.json and the note is removed once it has been on screen
// for a few seconds. A note still there at the next start means FDC2 stopped while showing that theme. After two
// of those in a row the built-in Standard theme is chosen instead and blockedTheme says which one was left out.
// The theme stays in the Library, so it can be picked again.
//
// A restart of the whole device (the ignition switched off) is not the theme's fault and does not count.

#include <QObject>
#include <QString>
#include <QTimer>

class Config;
class LayoutManager;

class StartGuard : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString blockedTheme READ blockedTheme NOTIFY changed)   // its name, "" = nothing was blocked
    Q_PROPERTY(QString blockedKey READ blockedKey NOTIFY changed)
public:
    explicit StartGuard(Config *config, QObject *parent = nullptr);

    void beforeStart();                       // before the theme is loaded: may switch config to the built-in theme
    void watch(LayoutManager *layouts);       // from now on every theme picked is watched too
    void onScreen();                          // the first picture is up: the few seconds start now

    QString blockedTheme() const { return m_blocked; }
    QString blockedKey() const { return m_blockedKey; }

signals:
    void changed();

private:
    void note(const QString &key, int tries);
    void settled();
    QString file() const;

    Config *m_cfg;
    QTimer m_settle;
    QString m_key, m_blocked, m_blockedKey;
    bool m_shown = false;
};
