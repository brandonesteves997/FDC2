// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "startguard.h"

#include "config.h"
#include "layoutmanager.h"

#include <QFile>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>

namespace {
constexpr int kTries = 2;                    // starts in a row that may fail before the theme is left out
constexpr int kSettleMs = 5000;              // on screen this long = it works

QString bootId()                             // changes when the device restarts ("" = can't tell)
{
    QFile f(QStringLiteral("/proc/sys/kernel/random/boot_id"));
    return f.open(QIODevice::ReadOnly) ? QString::fromLatin1(f.readAll()).trimmed() : QString();
}

QJsonObject readJson(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(f.readAll()).object() : QJsonObject();
}
}

StartGuard::StartGuard(Config *config, QObject *parent) : QObject(parent), m_cfg(config)
{
    m_settle.setSingleShot(true);
    m_settle.setInterval(kSettleMs);
    connect(&m_settle, &QTimer::timeout, this, &StartGuard::settled);
}

QString StartGuard::file() const { return m_cfg->dataDir() + "/starting.json"; }

void StartGuard::beforeStart()
{
    const QString standard = LayoutManager::builtinKeys().value(0);
    const QJsonObject last = readJson(file());
    QString key = m_cfg->layoutPreset();
    int failed = 0;
    if (last.value("theme").toString() == key && last.value("boot").toString() == bootId())
        failed = last.value("tries").toInt();
    if (failed >= kTries && key != standard) {
        m_blockedKey = key;
        m_blocked = readJson(m_cfg->dataDir() + "/layouts/" + key + ".json").value("name").toString(key);
        qWarning("Start: '%s' stopped FDC2 %d times in a row, showing the built-in theme", qPrintable(m_blocked), failed);
        QStringList hidden = m_cfg->hiddenLayouts();
        if (hidden.removeAll(standard) > 0)
            m_cfg->setHiddenLayouts(hidden);
        m_cfg->setLayoutPreset(standard);
        key = standard;
        failed = 0;
    }
    note(key, failed + 1);
}

void StartGuard::note(const QString &key, int tries)
{
    m_key = key;
    QSaveFile f(file());
    if (!f.open(QIODevice::WriteOnly))
        return;
    f.write(QJsonDocument(QJsonObject{ { "theme", key }, { "tries", tries }, { "boot", bootId() } }).toJson());
    f.commit();
}

void StartGuard::watch(LayoutManager *layouts)
{
    connect(layouts, &LayoutManager::changed, this, [this, layouts] {
        if (layouts->activeKey() == m_key)
            return;
        note(layouts->activeKey(), 1);
        if (m_shown)
            m_settle.start();
    });
    // put away by Android or closed: whatever ends FDC2 after that was not the theme
    if (auto *app = qobject_cast<QGuiApplication *>(QCoreApplication::instance()))
        connect(app, &QGuiApplication::applicationStateChanged, this, [this](Qt::ApplicationState s) {
            if (m_shown && (s == Qt::ApplicationHidden || s == Qt::ApplicationSuspended))
                settled();
        });
    connect(QCoreApplication::instance(), &QCoreApplication::aboutToQuit, this, &StartGuard::settled);
}

void StartGuard::onScreen()
{
    m_shown = true;
    m_settle.start();
}

void StartGuard::settled()
{
    m_settle.stop();
    QFile::remove(file());
    if (!m_blockedKey.isEmpty() && m_key == m_blockedKey) {      // picked again and it stayed up: nothing wrong now
        m_blocked.clear();
        m_blockedKey.clear();
        emit changed();
    }
}
