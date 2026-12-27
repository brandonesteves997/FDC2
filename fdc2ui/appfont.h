// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
// plugin trial: one typeface for both apps. The car image ships DejaVu Sans (BR2_PACKAGE_DEJAVU); the FDC2 Studio
// used whatever the computer had (DejaVu under WSL2, Segoe UI on Windows), so text widths could differ between the
// Studio canvas and the car. Both apps now load the same font files from the fdc2ui library and use them by default.
#pragma once
#include <QFont>
#include <QFontDatabase>
#include <QGuiApplication>

inline void fdc2InstallAppFont(QGuiApplication &app)
{
    // Qt sets aside room for every object a screen could ever have. The Studio's settings have outgrown its usual 4 MB (it
    // crashed while starting), so there is four times as much. It is only used when needed. Must be set before the QML engine.
    if (!qEnvironmentVariableIsSet("QV4_JS_MAX_STACK_SIZE"))
        qputenv("QV4_JS_MAX_STACK_SIZE", "16777216");
    const int id = QFontDatabase::addApplicationFont(QStringLiteral(":/fdc2fonts/fonts/DejaVuSans.ttf"));
    QFontDatabase::addApplicationFont(QStringLiteral(":/fdc2fonts/fonts/DejaVuSans-Bold.ttf"));
    for (const char *n : { "BodoniModa", "ChakraPetch", "Cinzel", "Michroma", "Saira" })      // the lettering an item can choose (Fonts.js)
        QFontDatabase::addApplicationFont(QStringLiteral(":/fdc2fonts/fonts/%1.ttf").arg(QLatin1String(n)));
    const QStringList fam = id >= 0 ? QFontDatabase::applicationFontFamilies(id) : QStringList();
    if (fam.isEmpty())
        return;                                   // keep the system font if the file could not be read
    QFont f(fam.first());
    f.setHintingPreference(QFont::PreferNoHinting);  // same letter widths at every size, on every machine
    app.setFont(f);
}
