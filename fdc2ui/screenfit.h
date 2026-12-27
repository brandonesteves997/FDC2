// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
// A theme on a screen of another shape than the one it was made for (spec: "Themes on other screens").
//
// The background picture keeps its shape and is cropped to fill the screen. Items used to be stretched to the new
// shape instead, so they no longer sat on the picture. Now both follow the same rule, worked out here for the car, the
// Android app and the Studio alike:
//   with a picture     the whole design is scaled until it covers the screen and centred (as the picture is), so every
//                      item keeps its shape and its place on the picture. What would hang off the edge is moved back on;
//                      items that sit on each other move together.
//   without a picture  nothing has to line up, so items spread out over the screen and only keep their own shape.
#pragma once
#include <QImageReader>
#include <QRectF>
#include <QRegularExpression>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

namespace ScreenFit {
// width / height of the screen a theme was made for: from its canvas size, else from an id like custom-9in-1280x720; 0 = unknown
double aspectOf(double w, double h, const QString &profileId);
// the design's own frame on the new screen, in fractions of that screen
QRectF frame(double designAspect, double screenAspect);
// items = [{ x, y, w, h, type ... }] in fractions of the design; returns [{ x, y, w, h }] in fractions of the new screen
QVariantList rects(const QVariantList &items, double designAspect, double screenAspect, bool picture);
// true when the items have to stay on a picture: a background picture, or a picture item over most of the screen
bool hasPicture(const QVariantList &items, bool background);
// the background picture's own place (x, y, s, r, a) for the new screen, so it shows exactly what the items were fitted to
QVariantMap picturePlace(const QVariantMap &place, double pictureAspect, double designAspect, double screenAspect);
}
