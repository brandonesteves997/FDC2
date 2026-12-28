// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// What is playing, published to QML as "Music" (the Music player widget, MusicWidget.qml): title, artist, album, cover, where
// it is in the song, and play, pause, skip and scrub.
// On Android: MediaTap.java, whichever app plays. In the Studio (and the desktop test): three made-up songs, so the widget can
// be styled. On FDC2 OS there is nothing to read yet: status "none".
// It listens only while a player on the screen asks for it: attach(id, pretend) when it shows, detach(id) when it goes.
#include <QColor>
#include <QElapsedTimer>
#include <QImage>
#include <QObject>
#include <QSet>
#include <QTimer>

class MediaState : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString status READ status NOTIFY changed)            // off | noaccess | none | last (the last song, nothing open now) | on
    Q_PROPERTY(QString seen READ seen NOTIFY changed)                // Menu > Settings: which apps tell Android what they play
    Q_PROPERTY(bool pretendNone READ pretendNone WRITE setPretendNone NOTIFY changed)      // the Studio: show it with nothing playing
    Q_PROPERTY(bool hasSong READ hasSong NOTIFY changed)
    Q_PROPERTY(bool playing READ playing NOTIFY changed)
    Q_PROPERTY(QString title READ title NOTIFY changed)
    Q_PROPERTY(QString artist READ artist NOTIFY changed)
    Q_PROPERTY(QString album READ album NOTIFY changed)
    Q_PROPERTY(QString app READ app NOTIFY changed)                  // the music app's name and package
    Q_PROPERTY(QString pkg READ pkg NOTIFY changed)
    Q_PROPERTY(bool canSeek READ canSeek NOTIFY changed)
    Q_PROPERTY(double length READ length NOTIFY changed)             // milliseconds, 0 = not known (radio)
    Q_PROPERTY(double position READ position NOTIFY moved)
    Q_PROPERTY(int stamp READ stamp NOTIFY coverChanged)             // goes up with every new cover
    Q_PROPERTY(bool hasCover READ hasCover NOTIFY coverChanged)
    Q_PROPERTY(bool hasColour READ hasColour NOTIFY coverChanged)    // the cover has a colour to take (not black and white)
    Q_PROPERTY(QColor colour READ colour NOTIFY coverChanged)
public:
    explicit MediaState(const QString &dataDir, QObject *parent = nullptr);
    QString status() const { return m_none ? QStringLiteral("last") : m_status; }
    QString seen() const;
    bool pretendNone() const { return m_none; }
    void setPretendNone(bool on) { if (on == m_none) return; m_none = on; emit changed(); }
    bool hasSong() const { return !m_title.isEmpty(); }
    bool playing() const { return m_playing; }
    QString title() const { return m_title; }
    QString artist() const { return m_artist; }
    QString album() const { return m_album; }
    QString app() const { return m_app; }
    QString pkg() const { return m_pkg; }
    bool canSeek() const { return m_seek; }
    double length() const { return m_len; }
    double position() const { return m_pos; }
    int stamp() const { return m_stamp; }
    bool hasCover() const { return !m_cover.isNull(); }
    bool hasColour() const { return m_colour.isValid(); }
    QColor colour() const { return m_colour; }
    QImage cover() const { return m_cover; }
    QImage blurred() const { return m_blur; }

    Q_INVOKABLE void attach(const QString &id, bool pretend);
    Q_INVOKABLE void detach(const QString &id);
    Q_INVOKABLE void toggle();
    Q_INVOKABLE void next();
    Q_INVOKABLE void previous();
    Q_INVOKABLE void seek(double ms);
    Q_INVOKABLE QString like();                   // likes the song in the app that plays it: "liked", "already" or "no" (that app offers no way)
    Q_INVOKABLE QString appToOpen() const;        // the app of the song, else the device's own music app
    static QColor mainColour(const QImage &cover);

signals:
    void changed();
    void moved();
    void coverChanged();

private:
    void tick();
    void song(int n);
    void setCover(const QImage &img);
    void control(const char *what, double ms = 0);
    void keep();                                  // the last song, for the next start
    void recall();
    QString m_dir, m_status = "off", m_title, m_artist, m_album, m_app, m_pkg, m_kept;
    bool m_playing = false, m_seek = false, m_pretend = false, m_none = false;
    double m_len = 0, m_pos = 0;
    int m_stamp = 0, m_seen = -1, m_song = 0;
    QImage m_cover, m_blur;
    QColor m_colour;
    QSet<QString> m_users;
    QTimer m_timer;
    QElapsedTimer m_clock;
};
