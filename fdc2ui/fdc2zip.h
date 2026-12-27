// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// Minimal ZIP reader/writer for .fdc2theme packages (phase S1).
// Writes "stored" (uncompressed) entries only: theme files are small and the PNG art inside is
// already compressed. Reads stored entries; a zip re-packed by another tool with compression is
// refused with a clear message (re-save it in the FDC2 Studio).
// The core uses only the C++ standard library so it can be unit-tested without Qt.

#include <cstdint>
#include <map>
#include <string>
#include <vector>

namespace fdc2zip {

using Bytes = std::string;                       // raw bytes (may contain zeros)
using Entries = std::map<std::string, Bytes>;    // file name inside the zip -> contents

uint32_t crc32(const Bytes &data);

// Builds a complete zip file in memory. Entry order follows the map (sorted by name).
Bytes write(const Entries &entries);

// Parses a zip file. Returns false and fills *error when it cannot be read.
bool read(const Bytes &zip, Entries *out, std::string *error);

} // namespace fdc2zip

#ifdef QT_CORE_LIB
#include <QByteArray>
#include <QMap>
#include <QString>

namespace fdc2zip {
// Qt helpers: QString names (UTF-8 in the zip), QByteArray contents.
QByteArray writeQt(const QMap<QString, QByteArray> &entries);
bool readQt(const QByteArray &zip, QMap<QString, QByteArray> *out, QString *error);
} // namespace fdc2zip
#endif
