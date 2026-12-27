// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "fdc2zip.h"

namespace fdc2zip {

namespace {
void put16(Bytes &b, uint32_t v) { b.push_back(char(v & 0xFF)); b.push_back(char((v >> 8) & 0xFF)); }
void put32(Bytes &b, uint32_t v) { put16(b, v & 0xFFFF); put16(b, (v >> 16) & 0xFFFF); }
uint32_t get16(const Bytes &b, size_t p) { return uint32_t(uint8_t(b[p])) | (uint32_t(uint8_t(b[p + 1])) << 8); }
uint32_t get32(const Bytes &b, size_t p) { return get16(b, p) | (get16(b, p + 2) << 16); }

const uint32_t kLocalSig = 0x04034b50, kCentralSig = 0x02014b50, kEndSig = 0x06054b50;
const uint32_t kUtf8Flag = 0x0800;
const uint32_t kDosTime = 0;                          // 00:00:00
const uint32_t kDosDate = (1 << 5) | 1;               // 1980-01-01 (fixed: same theme gives the same file)

// A name is safe when it is relative and never climbs out of the package folder.
bool safeName(const std::string &n)
{
    if (n.empty() || n[0] == '/' || n[0] == '\\' || n.find(':') != std::string::npos)
        return false;
    size_t start = 0;
    while (start <= n.size()) {
        size_t end = n.find_first_of("/\\", start);
        if (end == std::string::npos)
            end = n.size();
        if (n.compare(start, end - start, "..") == 0)
            return false;
        start = end + 1;
    }
    return true;
}
} // namespace

uint32_t crc32(const Bytes &data)
{
    static uint32_t table[256];
    static bool ready = false;
    if (!ready) {
        for (uint32_t i = 0; i < 256; ++i) {
            uint32_t c = i;
            for (int k = 0; k < 8; ++k)
                c = (c & 1) ? 0xEDB88320u ^ (c >> 1) : c >> 1;
            table[i] = c;
        }
        ready = true;
    }
    uint32_t c = 0xFFFFFFFFu;
    for (unsigned char ch : data)
        c = table[(c ^ ch) & 0xFF] ^ (c >> 8);
    return c ^ 0xFFFFFFFFu;
}

Bytes write(const Entries &entries)
{
    Bytes out, central;
    uint32_t count = 0;
    for (const auto &e : entries) {
        const std::string &name = e.first;
        const Bytes &data = e.second;
        const uint32_t crc = crc32(data);
        const uint32_t offset = uint32_t(out.size());
        put32(out, kLocalSig);
        put16(out, 20);                   // version needed: 2.0
        put16(out, kUtf8Flag);
        put16(out, 0);                    // method 0 = stored
        put16(out, kDosTime);
        put16(out, kDosDate);
        put32(out, crc);
        put32(out, uint32_t(data.size()));
        put32(out, uint32_t(data.size()));
        put16(out, uint32_t(name.size()));
        put16(out, 0);                    // no extra field
        out += name;
        out += data;

        put32(central, kCentralSig);
        put16(central, 20);               // made by: 2.0
        put16(central, 20);
        put16(central, kUtf8Flag);
        put16(central, 0);
        put16(central, kDosTime);
        put16(central, kDosDate);
        put32(central, crc);
        put32(central, uint32_t(data.size()));
        put32(central, uint32_t(data.size()));
        put16(central, uint32_t(name.size()));
        put16(central, 0);                // extra
        put16(central, 0);                // comment
        put16(central, 0);                // disk
        put16(central, 0);                // internal attributes
        put32(central, 0);                // external attributes
        put32(central, offset);
        central += name;
        ++count;
    }
    const uint32_t cdOffset = uint32_t(out.size());
    out += central;
    put32(out, kEndSig);
    put16(out, 0);
    put16(out, 0);
    put16(out, count);
    put16(out, count);
    put32(out, uint32_t(central.size()));
    put32(out, cdOffset);
    put16(out, 0);                        // comment length
    return out;
}

bool read(const Bytes &zip, Entries *out, std::string *error)
{
    auto fail = [error](const std::string &m) { if (error) *error = m; return false; };
    out->clear();
    if (zip.size() < 22)
        return fail("not a theme file (too small)");
    // the end record sits in the last 22 + 65535 bytes
    size_t end = std::string::npos;
    const size_t lowest = zip.size() > 22 + 65535 ? zip.size() - 22 - 65535 : 0;
    for (size_t p = zip.size() - 22 + 1; p-- > lowest;) {
        if (get32(zip, p) == kEndSig) { end = p; break; }
    }
    if (end == std::string::npos)
        return fail("not a theme file (no zip directory)");
    const uint32_t count = get16(zip, end + 10);
    const uint32_t cdSize = get32(zip, end + 12);
    const uint32_t cdOffset = get32(zip, end + 16);
    if (size_t(cdOffset) + cdSize > end)
        return fail("damaged theme file (directory outside the file)");
    size_t p = cdOffset;
    for (uint32_t i = 0; i < count; ++i) {
        if (p + 46 > zip.size() || get32(zip, p) != kCentralSig)
            return fail("damaged theme file (bad directory entry)");
        const uint32_t method = get16(zip, p + 10);
        const uint32_t crc = get32(zip, p + 16);
        const uint32_t csize = get32(zip, p + 20);
        const uint32_t usize = get32(zip, p + 24);
        const uint32_t nlen = get16(zip, p + 28), xlen = get16(zip, p + 30), clen = get16(zip, p + 32);
        const uint32_t local = get32(zip, p + 42);
        if (p + 46 + nlen > zip.size())
            return fail("damaged theme file (name outside the file)");
        const std::string name = zip.substr(p + 46, nlen);
        p += 46 + nlen + xlen + clen;
        if (!name.empty() && (name.back() == '/' || name.back() == '\\'))
            continue;                     // folder entry
        if (!safeName(name))
            return fail("unsafe file name inside the theme: " + name);
        if (method != 0)
            return fail("compressed theme file (re-save it in the FDC2 Studio): " + name);
        if (size_t(local) + 30 > zip.size() || get32(zip, local) != kLocalSig)
            return fail("damaged theme file (bad file header): " + name);
        const size_t data = size_t(local) + 30 + get16(zip, local + 26) + get16(zip, local + 28);
        if (csize != usize || data + csize > zip.size())
            return fail("damaged theme file (data outside the file): " + name);
        Bytes body = zip.substr(data, csize);
        if (crc32(body) != crc)
            return fail("damaged theme file (checksum wrong): " + name);
        (*out)[name] = std::move(body);
    }
    return true;
}

} // namespace fdc2zip

#ifdef QT_CORE_LIB
namespace fdc2zip {
QByteArray writeQt(const QMap<QString, QByteArray> &entries)
{
    Entries e;
    for (auto it = entries.cbegin(); it != entries.cend(); ++it)
        e[it.key().toUtf8().toStdString()] = it.value().toStdString();
    const Bytes z = write(e);
    return QByteArray(z.data(), qsizetype(z.size()));
}

bool readQt(const QByteArray &zip, QMap<QString, QByteArray> *out, QString *error)
{
    Entries e;
    std::string err;
    out->clear();
    if (!read(zip.toStdString(), &e, &err)) {
        if (error)
            *error = QString::fromStdString(err);
        return false;
    }
    for (const auto &kv : e)
        out->insert(QString::fromUtf8(kv.first.data(), qsizetype(kv.first.size())),
                    QByteArray(kv.second.data(), qsizetype(kv.second.size())));
    return true;
}
} // namespace fdc2zip
#endif
