// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// Code widgets: widgets people write themselves in QML (Studio library: widgets/my widgets/<name>/, README there).
//
//   widget.json   { "name": "Speed ring", "author": "...", "about": "...", "settings": [ { "k", "n", "kind": number | switch | colour | choice,
//                   "std", "from", "to", "step", "unit", "options": [ { "k", "n" } ] } ] }
//   Widget.qml    an Item that fills the space it is given. It gets three objects: car (the readings), look (the theme's
//                 colours) and settings (its own settings by their k). Pictures and .js files beside it can be used.
//
// It is somebody's program, so it runs shut in: its own QML engine that only knows QtQuick and the files in its folder, no
// network, no access to the app's own objects. It still has to be allowed once per device, and again when its files change.
// A theme carries the code widgets it uses in code/<name>/ (ThemePackage::addCode / installCode).

#include <QObject>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQmlPropertyMap>
#include <QQuickItem>
#include <QTimer>
#include <QVariantMap>
#include <memory>

class CodeWidgets : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList list READ list NOTIFY changed)       // every one in the folder: { id, name, about, author, problem, allowed, settings }
    // one permission for all of them (the app: Setup and permissions, Settings; the Studio: a widget's Style tab). They stay shut in either way
    Q_PROPERTY(bool all READ all WRITE setAll NOTIFY changed)
    Q_PROPERTY(bool answered READ answered NOTIFY changed)       // it has been asked, whatever the answer was
    Q_PROPERTY(int stamp READ stamp NOTIFY changed)              // goes up on every change, for bindings that ask info()
public:
    CodeWidgets(const QString &folder, const QString &okFile, QObject *vehicle, QObject *config, QObject *parent = nullptr);
    ~CodeWidgets() override { if (s_self == this) s_self = nullptr; }
    static CodeWidgets *instance() { return s_self; }
    void setFolder(const QString &folder);
    QString folder() const { return m_folder; }
    QVariantList list() const { return m_list; }
    int stamp() const { return m_stamp; }
    Q_INVOKABLE QVariantMap info(const QString &id) const;       // {} when it is not on this device
    Q_INVOKABLE bool allowed(const QString &id) const;
    Q_INVOKABLE void allow(const QString &id, bool on = true);
    bool all() const { return m_ok.contains(QStringLiteral("all")); }
    void setAll(bool on);
    bool answered() const { return all() || m_ok.contains(QStringLiteral("asked")); }
    Q_INVOKABLE void setAnswered();
    Q_INVOKABLE void rescan();
    // the ones a theme brought: they run in that theme, but are not among your own parts (their names are kept in .from_themes)
    static QStringList brought(const QString &folder);
    static void setBrought(const QString &folder, const QStringList &names, bool on);
    QQmlPropertyMap *car() { return &m_car; }
    void want(bool on);                                          // a widget is showing: keep the readings fresh
    static QString check(const QString &dir);                    // what is wrong with it, in words ("" = fine)
    static QByteArray hashOf(const QString &dir);
    static bool goodId(const QString &id);
signals:
    void changed();
private:
    void tick();
    void save();
    static CodeWidgets *s_self;
    QString m_folder, m_okFile;
    QObject *m_vehicle, *m_config;
    QVariantList m_list;
    QStringList m_ok;                                            // the hashes that were allowed
    int m_stamp = 0, m_users = 0;
    QQmlPropertyMap m_car;
    QTimer m_timer;
};

// The item that shows one (CodeWidget { wid; settings; look }).
class CodeWidget : public QQuickItem
{
    Q_OBJECT
    Q_PROPERTY(QString wid READ wid WRITE setWid NOTIFY widChanged)
    Q_PROPERTY(QVariantMap settings READ settings WRITE setSettings NOTIFY settingsChanged)
    Q_PROPERTY(QVariantMap look READ look WRITE setLook NOTIFY lookChanged)
    Q_PROPERTY(QString state READ stateName NOTIFY stateChanged2)   // ok | missing | blocked | error
    Q_PROPERTY(QString problem READ problem NOTIFY stateChanged2)
public:
    explicit CodeWidget(QQuickItem *parent = nullptr);
    ~CodeWidget() override;
    QString wid() const { return m_wid; }
    void setWid(const QString &w);
    QVariantMap settings() const { return m_settings; }
    void setSettings(const QVariantMap &m);
    QVariantMap look() const { return m_look; }
    void setLook(const QVariantMap &m);
    QString stateName() const { return m_state; }
    QString problem() const { return m_problem; }
signals:
    void widChanged();
    void settingsChanged();
    void lookChanged();
    void stateChanged2();
protected:
    void geometryChange(const QRectF &n, const QRectF &o) override;
    void componentComplete() override;
private:
    void load();
    void unload();
    void set(const QString &s, const QString &p = QString());
    void fill();
    QString m_wid, m_state = QStringLiteral("missing"), m_problem;
    QVariantMap m_settings, m_look;
    std::unique_ptr<QQmlEngine> m_engine;
    std::unique_ptr<QQmlPropertyMap> m_set, m_lk;
    QQuickItem *m_item = nullptr;
    QByteArray m_loaded;                                         // wid + hash of what is running
    bool m_counted = false;
};
