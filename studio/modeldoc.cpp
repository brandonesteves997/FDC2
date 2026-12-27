// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "modeldoc.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QImageReader>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QStandardPaths>
#include <QUrl>
#include <QtMath>
#include <algorithm>
#include <cstring>
#include <memory>
#ifdef FDC2_HAVE_WIDGETS
#include <QFileDialog>
#endif

namespace {
QVector3D vec(const QVariant &v, const QVector3D &def = {}) { const QVariantList l = v.toList(); return l.size() == 3 ? QVector3D(l[0].toFloat(), l[1].toFloat(), l[2].toFloat()) : def; }
QVariantList arr(const QVector3D &v) { auto r = [](float x) { return std::round(double(x) * 10000) / 10000; }; return { r(v.x()), r(v.y()), r(v.z()) }; }
QJsonObject readJson(const QString &f) { QFile x(f); return x.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(x.readAll()).object() : QJsonObject(); }
QString pretty(QString n) { n.replace('_', ' '); n = n.simplified(); return n.isEmpty() ? n : n.left(1).toUpper() + n.mid(1); }
bool copyDir(const QString &from, const QString &to)
{
    QDir().mkpath(to); bool ok = true;
    for (const QFileInfo &f : QDir(from).entryInfoList(QDir::Files | QDir::Hidden)) { QFile::remove(to + "/" + f.fileName()); ok = QFile::copy(f.absoluteFilePath(), to + "/" + f.fileName()) && ok; }
    return ok;
}
QString matOf(const QString &file) { return file.mid(file.indexOf('_') + 1).chopped(4); }

// a tied part from Blender (Tie_speed_stretch ...) written the editor's way, doing exactly the same
QVariantMap fromTie(const QString &value, const QString &action, const QVariantMap &range)
{
    QVariantMap d{ { "follow", value } };
    for (const char *k : { "from", "to" }) if (range.contains(k)) d[k] = range.value(k);
    const double turns = value == QLatin1String("rpm") ? 30.4 : 3.47, amt = range.value("amount", 1).toDouble();
    auto set = [&](const char *what, int axis, double n) { d["do"] = QString::fromLatin1(what); d["axis"] = axis; d["amount"] = n; };
    if (action == "stretch") { set("grow", 2, 1.5); d["base"] = 0.3; }
    else if (action == "grow") { set("grow", 3, 1.5); d["base"] = 0.3; }
    else if (action == "spin") set("spin", 2, turns);
    else if (action == "roll") set("spin", 0, turns);
    else if (action == "turn") set("turn", 1, -30);
    else if (action == "tilt") set("turn", 0, 30);
    else if (action == "lean") set("turn", 2, 30);
    else if (action == "lift") set("move", 1, amt);
    else if (action == "slide") set("move", 0, amt);
    else if (action == "push") set("move", 2, amt);
    else { d["do"] = action; if (action == "glow") d["amount"] = 1; }          // glow, colour, show, hide
    return d;
}
QVariantMap rangeFor(const QVariantMap &ranges, const QString &who, const QString &value, const QString &action)
{
    for (const QString &w : { who, QStringLiteral("*") }) {
        const QVariantMap r = ranges.value(w).toMap();
        for (const QString &k : { value + "_" + action, value }) if (r.contains(k)) return r.value(k).toMap();
    }
    return {};
}
} // namespace

ModelDoc::ModelDoc(const QString &libRoot, const QString &workDir, std::function<QString()> python, QObject *parent)
    : QObject(parent), m_root(libRoot), m_work(workDir), m_python(std::move(python)) {}

// ---------------------------------------------------------------- the list
QString ModelDoc::pictureFor(const QString &kind, const QString &id) const
{
    const QString p = m_work + "/pics/" + kind + "_" + id + "_" + QString::number(QFileInfo(folder(kind, id) + "/model.json").lastModified().toSecsSinceEpoch()) + ".png";
    return QFileInfo::exists(p) ? QUrl::fromLocalFile(p).toString() : QString();
}

void ModelDoc::savePicture(const QString &kind, const QString &id, const QImage &img)
{
    if (img.isNull()) return;
    QDir d(m_work + "/pics"); d.mkpath(".");
    for (const QString &old : d.entryList({ kind + "_" + id + "_*.png" })) d.remove(old);
    img.save(d.filePath(kind + "_" + id + "_" + QString::number(QFileInfo(folder(kind, id) + "/model.json").lastModified().toSecsSinceEpoch()) + ".png"));
}

// a model at rest, for its picture in the list: { bins: [{ file, mat, at }], info, lo, hi }
QVariantMap ModelDoc::atRest(const QString &kind, const QString &id) const
{
    const QString dir = folder(kind, id); const QVariantMap o = readJson(dir + "/model.json").toVariantMap(); const QVariantList bp = o.value("behaviour").toMap().value("parts").toList(), ties = o.value("ties").toList();
    QVariantList bins; QVector3D lo(1e9f, 1e9f, 1e9f), hi = -lo;
    for (const QFileInfo &b : QDir(dir).entryInfoList({ "*.bin" }, QDir::Files, QDir::Name)) {
        const QString g = b.fileName().section('_', 0, 0), m = matOf(b.fileName()); QVector3D at;
        if (m == "beam" || m == "shadow") continue;                    // light on the road is not the model
        if (g.startsWith("wheel")) at = vec(o.value("wheels").toMap().value(g.mid(5)));
        else for (const QVariant &t : g.startsWith("tie") ? ties : bp) if (t.toMap().value("group").toString() == g) at = vec(t.toMap().value(g.startsWith("tie") ? "at" : "pivot"));
        QFile f(b.absoluteFilePath()); quint32 n = 0; if (!f.open(QIODevice::ReadOnly) || f.read(reinterpret_cast<char *>(&n), 4) != 4) continue;
        f.seek(8); const QByteArray v = f.read(qint64(n) * 24); const float *q = reinterpret_cast<const float *>(v.constData()); const int step = qMax(1, int(n) / 4000);
        for (int i = 0; i < int(v.size() / 24); i += step) for (int c = 0; c < 3; ++c) { lo[c] = qMin(lo[c], q[i * 6 + c] + at[c]); hi[c] = qMax(hi[c], q[i * 6 + c] + at[c]); }
        bins << QVariantMap{ { "file", b.absoluteFilePath() }, { "mat", m }, { "at", arr(at) } };
    }
    return { { "bins", bins }, { "info", o }, { "dir", dir }, { "lo", arr(lo) }, { "hi", arr(hi) } };
}

QVariantList ModelDoc::list(const QString &kind) const
{
    QVariantList out;
    const QDir root(m_root + "/widgets/models/" + kind);
    for (const QFileInfo &fi : root.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name)) {
        const QJsonObject o = readJson(fi.absoluteFilePath() + "/model.json");
        if (o.isEmpty()) continue;
        qint64 tris = 0;
        for (const QFileInfo &b : QDir(fi.absoluteFilePath()).entryInfoList({ "*.bin" }, QDir::Files)) {
            QFile f(b.absoluteFilePath()); quint32 n[2] = { 0, 0 };
            if (f.open(QIODevice::ReadOnly) && f.read(reinterpret_cast<char *>(n), 8) == 8) tris += n[1] / 3;
        }
        out << QVariantMap{ { "id", fi.fileName() }, { "name", o.value("name").toString(fi.fileName()) }, { "tris", tris }, { "pic", pictureFor(kind, fi.fileName()) } };
    }
    return out;
}

// ---------------------------------------------------------------- reading
void ModelDoc::addPiece(Piece p)
{
    p.lo = QVector3D(1e9f, 1e9f, 1e9f); p.hi = -p.lo;
    for (int i = 0; i + 5 < p.v.size(); i += 6) for (int k = 0; k < 3; ++k) { p.lo[k] = qMin(p.lo[k], p.v[i + k]); p.hi[k] = qMax(p.hi[k], p.v[i + k]); }
    m_pieces << std::move(p);
}

// one .bin, taken apart into the pieces that do not touch each other. Gives their numbers
QVariantList ModelDoc::readBin(const QString &file, const QString &mat, const QVector3D &shift, const QString &object)
{
    QVariantList out;
    QFile f(file);
    if (!f.open(QIODevice::ReadOnly)) return out;
    const QByteArray all = f.readAll();
    quint32 nv = 0, ni = 0;
    if (all.size() < 8) return out;
    std::memcpy(&nv, all.constData(), 4); std::memcpy(&ni, all.constData() + 4, 4);
    const qint64 plain = 8 + qint64(nv) * 24 + qint64(ni) * 4, more = all.size() - plain, n4 = qint64(nv) * 4;
    if (more < 0 || ni % 3 || (more != 0 && more != n4 && more != 2 * n4 && more != 3 * n4)) return out;
    const bool painted = more == n4 || more == 3 * n4, mapped = more >= 2 * n4;
    const float *V = reinterpret_cast<const float *>(all.constData() + 8);
    const quint32 *I = reinterpret_cast<const quint32 *>(all.constData() + 8 + qint64(nv) * 24);
    const quint32 *C = reinterpret_cast<const quint32 *>(all.constData() + plain);
    const float *U = reinterpret_cast<const float *>(all.constData() + plain + (painted ? n4 : 0));
    QVector<quint32> up(int(nv), 0);
    for (quint32 i = 0; i < nv; ++i) up[i] = i;
    auto root = [&](quint32 i) { while (up[i] != i) { up[i] = up[up[i]]; i = up[i]; } return i; };
    auto join = [&](quint32 a, quint32 b) { a = root(a); b = root(b); if (a != b) up[qMax(a, b)] = qMin(a, b); };
    QHash<quint64, quint32> at; at.reserve(int(nv));
    for (quint32 i = 0; i < nv; ++i) {                                // points in the same place are one point (each face has its own copy)
        auto q = [&](int k) { return quint64(qint64(qRound64(double(V[i * 6 + k]) * 5000.0)) & 0x1FFFFF); };
        const quint64 key = (q(0) << 42) | (q(1) << 21) | q(2);
        const auto it = at.constFind(key);
        if (it == at.constEnd()) at.insert(key, i); else join(*it, i);
    }
    for (quint32 t = 0; t < ni; t += 3) { if (I[t] >= nv || I[t + 1] >= nv || I[t + 2] >= nv) return out; join(I[t], I[t + 1]); join(I[t], I[t + 2]); }
    QHash<quint32, int> which; QVector<int> size;
    QVector<int> of(int(ni / 3), 0);
    for (quint32 t = 0; t < ni / 3; ++t) { const quint32 r = root(I[t * 3]); auto it = which.find(r); if (it == which.end()) { it = which.insert(r, size.size()); size << 0; } of[int(t)] = *it; ++size[*it]; }
    int crumbs = -1;
    if (size.size() > 1500)                                           // a model of thousands of specks: the small ones stay together
        for (int k = 0; k < size.size(); ++k) if (size[k] < 60) { if (crumbs < 0) crumbs = k; else size[k] = -1; }
    QVector<Piece> ps(size.size());
    QVector<int> seen(int(nv), -1), num(int(nv), 0);
    QVector<QVector<quint32>> tri(size.size());
    for (int t = 0; t < of.size(); ++t) { int k = of[t]; if (size[k] < 0) k = crumbs; for (int c = 0; c < 3; ++c) tri[k] << I[t * 3 + c]; }
    const int m = material(mat);
    for (int k = 0; k < tri.size(); ++k) {
        if (tri[k].isEmpty()) continue;
        Piece p; p.mat = m; p.object = object; p.idx.reserve(tri[k].size());
        for (quint32 i : tri[k]) {
            if (seen[int(i)] != k) {
                seen[int(i)] = k; num[int(i)] = p.v.size() / 6;
                for (int c = 0; c < 3; ++c) p.v << V[i * 6 + c] + shift[c];
                for (int c = 3; c < 6; ++c) p.v << V[i * 6 + c];
                if (painted) p.paint << C[i];
                if (mapped) p.uv << U[i * 2] << U[i * 2 + 1];
            }
            p.idx << quint32(num[int(i)]);
        }
        out << int(m_pieces.size());
        addPiece(std::move(p));
    }
    return out;
}

bool ModelDoc::open(const QString &kind, const QString &id)
{
    const QString dir = m_id == "\n" ? m_work + "/in/out" : folder(kind, id);        // "\n": an upload being opened for the first time
    const QVariantMap o = readJson(dir + "/model.json").toVariantMap();
    if (o.isEmpty()) { say(QStringLiteral("That model cannot be read")); return false; }
    m_pieces.clear(); m_mats.clear(); m_past.clear(); m_built.clear(); m_meshes.clear();
    QDir(m_work + "/live").removeRecursively(); QDir().mkpath(m_work + "/live");
    if (m_id != "\n") QDir(m_work + "/tex").removeRecursively();
    const QVariantMap beh = o.value("behaviour").toMap(), ranges = o.contains("ranges") ? o.value("ranges").toMap() : beh.value("ranges").toMap();
    const QVariantList bparts = beh.value("parts").toList(), ties = o.value("ties").toList(), objs = o.value("objects").toList();
    QHash<QString, QVariantList> made;                                // group -> its pieces
    QStringList order;
    for (const QFileInfo &b : QDir(dir).entryInfoList({ "*.bin" }, QDir::Files, QDir::Name)) {
        const QString g = b.fileName().section('_', 0, 0);
        QVector3D shift; QString object;
        if (g.startsWith("wheel")) shift = vec(o.value("wheels").toMap().value(g.mid(5)));
        else if (g.startsWith("tie")) { for (const QVariant &t : ties) if (t.toMap().value("group").toString() == g) shift = vec(t.toMap().value("at")); }
        else if (g.startsWith('p') && g != "part") { for (const QVariant &t : bparts) if (t.toMap().value("group").toString() == g) shift = vec(t.toMap().value("pivot")); }
        else if (g.startsWith('o')) object = objs.value(g.mid(1).toInt()).toString();
        const QString into = g.startsWith('o') || g == "part" ? QStringLiteral("body") : g;
        if (!made.contains(into)) order << into;
        made[into] += readBin(b.absoluteFilePath(), matOf(b.fileName()), shift, object);
    }
    QVariantList parts;
    auto add = [&](const QString &name, const QString &role, const QString &g, const QVector3D &pivot, QVariantMap extra = {}) {
        extra.insert("uid", "u" + QString::number(++m_serial)); extra.insert("name", name); extra.insert("role", role); extra.insert("pivot", arr(pivot)); extra.insert("pieces", made.value(g));
        if (!extra.contains("does")) extra.insert("does", QVariantList());
        if (!extra.contains("parent")) extra.insert("parent", "");
        parts << extra;
    };
    add(QStringLiteral("Body"), "body", "body", {});
    if (made.contains("roof")) add(QStringLiteral("Folding roof"), "roof", "roof", {});
    for (const auto &w : { qMakePair("fl", "Front left wheel"), qMakePair("fr", "Front right wheel"), qMakePair("rl", "Rear left wheel"), qMakePair("rr", "Rear right wheel") })
        if (made.contains(QString("wheel") + w.first)) add(w.second, "wheel", QString("wheel") + w.first, vec(o.value("wheels").toMap().value(w.first)), { { "wheel", w.first } });
    QStringList names;
    auto unique = [&](QString n) { const QString b = n; for (int i = 2; names.contains(n); ++i) n = b + " " + QString::number(i); names << n; return n; };
    for (const QVariant &v : ties) {
        const QVariantMap t = v.toMap(); QVariantList does = t.value("does").toList();
        if (!t.contains("does"))
            for (const QVariant &d : t.contains("drivers") ? t.value("drivers").toList() : QVariantList{ t })
                does << fromTie(d.toMap().value("value").toString(), d.toMap().value("action").toString(), rangeFor(ranges, t.value("name").toString(), d.toMap().value("value").toString(), d.toMap().value("action").toString()));
        QString n = t.value("name").toString();
        if (n.startsWith("Tie_")) { const QString tail = n.section('_', 3); n = pretty(!tail.isEmpty() ? tail : n.section('_', 1).replace('+', QStringLiteral(" and "))); }
        if (n.isEmpty()) n = pretty(t.value("value").toString() + " " + t.value("action").toString());
        add(unique(n), "part", t.value("group").toString(), vec(t.value("at")), { { "does", does } });
    }
    // jointed parts, their poses, and the simple rules turned into actions; what has no plain form here stays a rule
    QVariantList rules, keep;
    for (const QVariant &v : beh.value("rules").toList()) rules << v;
    QHash<QString, QVariantList> does;
    for (const QVariant &v : rules) {
        const QVariantMap r = v.toMap(); const QString part = r.value("part").toString();
        const bool plain = part != "model" && !r.contains("keys") && !r.contains("spin") && !r.contains("by");
        if (!plain) { keep << r; continue; }
        QVariantMap d{ { "follow", r.value("when") } };
        for (const char *k : { "from", "to" }) if (r.contains(k)) d[k] = r.value(k);
        const QVariantList rot = r.value("rotate").toList(), gr = r.value("grow").toList();
        for (int k = 0; k < rot.size() && k < 3; ++k) if (!qFuzzyIsNull(rot[k].toDouble())) { QVariantMap e = d; e["do"] = "turn"; e["axis"] = k; e["amount"] = rot[k]; does[part] << e; }
        if (r.value("glow").toBool()) { QVariantMap e = d; e["do"] = "glow"; e["amount"] = 1; does[part] << e; }
        if (r.value("show").toBool()) { QVariantMap e = d; e["do"] = "show"; does[part] << e; }
        if (gr.size() == 2) { QVariantMap e = d; e["do"] = "grow"; e["axis"] = 3; e["base"] = gr[0]; e["amount"] = gr[1]; does[part] << e; }
    }
    for (const QVariant &v : bparts) {
        const QVariantMap b = v.toMap(); const QString n = b.value("name").toString();
        QVariantMap extra{ { "parent", b.value("parent").toString() }, { "does", b.value("does").toList() + does.value(n) } };
        for (const char *k : { "bend", "only" }) if (b.contains(k)) extra[k] = b.value(k);
        names << n; add(n, "part", b.value("group").toString(), vec(b.value("pivot")), extra);
    }
    QVariantMap st{ { "name", o.value("name", id) }, { "parts", parts }, { "rules", keep }, { "states", beh.value("states").toList() }, { "centre", beh.value("centre", QVariantList{ 0, 1, 0 }) },
                    { "whole", beh.contains("whole") ? beh.value("whole") : QVariantMap{ { "pivot", QVariantList{ 0, 0, 0 } }, { "does", QVariantList() } } },
                    { "place", o.contains("place") ? o.value("place") : QVariantMap{ { "pos", QVariantList{ 0, 0, 0 } }, { "rot", QVariantList{ 0, 0, 0 } }, { "scale", 1 } } } };
    for (const char *k : { "colours", "rough", "metal", "glow", "alpha", "maps" }) st[k] = o.value(k).toMap();
    for (const char *k : { "spacing", "offset", "length" }) if (o.contains(k)) st[k] = o.value(k);
    m_extra = o;
    for (const char *k : { "name", "kind", "parts", "ties", "wheels", "objects", "ranges", "behaviour", "colours", "rough", "metal", "glow", "alpha", "maps", "place", "spacing", "offset", "length" }) m_extra.remove(k);
    QVariantMap bx = beh;
    for (const char *k : { "parts", "rules", "states", "centre", "whole", "ranges", "place" }) bx.remove(k);
    m_extra["~behaviour"] = bx;
    m_kind = kind; m_id = id;
    m_tris = 0; for (const Piece &p : m_pieces) m_tris += p.idx.size() / 3;
    m_state = st; m_past = { st }; m_at = m_savedAt = 0;
    build();
    emit changed();
    return true;
}

void ModelDoc::close()
{
    m_id.clear(); m_kind.clear(); m_state.clear(); m_pieces.clear(); m_mats.clear(); m_past.clear(); m_built.clear(); m_meshes.clear(); m_at = m_savedAt = 0;
    QDir(m_work + "/live").removeRecursively(); QDir(m_work + "/tex").removeRecursively();
    emit meshesChanged(); emit changed();
}

// ---------------------------------------------------------------- changing
void ModelDoc::changeLive(const QVariantMap &s) { m_state = s; build(); emit changed(); }

void ModelDoc::change(const QVariantMap &s)
{
    if (m_savedAt > m_at) m_savedAt = -1;
    while (m_past.size() > m_at + 1) m_past.removeLast();
    m_past << s; m_at = m_past.size() - 1;
    if (m_past.size() > 80) { m_past.removeFirst(); --m_at; --m_savedAt; }
    changeLive(s);
}
void ModelDoc::undo() { if (canUndo()) { m_state = m_past[--m_at]; build(); emit changed(); } }
void ModelDoc::redo() { if (canRedo()) { m_state = m_past[++m_at]; build(); emit changed(); } }

// the triangles of some pieces that have one material, measured from pivot. tile > 0: a texture laid on from the sides, that many metres wide
QByteArray ModelDoc::bin(const QVector<int> &pieces, const QVector3D &pivot, const QString &mat, double tile) const
{
    QByteArray V, I, C, U;
    quint32 nv = 0, ni = 0; const int m = mat.isEmpty() ? -1 : m_mats.indexOf(mat);
    bool painted = false, mapped = tile > 0;
    for (int k : pieces) if (k >= 0 && k < m_pieces.size() && (m < 0 || m_pieces[k].mat == m)) { painted |= !m_pieces[k].paint.isEmpty() && tile <= 0; mapped |= !m_pieces[k].uv.isEmpty() && m >= 0; }
    auto put = [&](const Piece &p, quint32 i) {
        float q[6]; for (int c = 0; c < 6; ++c) q[c] = p.v[int(i) * 6 + c] - (c < 3 ? pivot[c] : 0.f);
        V.append(reinterpret_cast<const char *>(q), 24);
        if (painted) { const quint32 c = p.paint.isEmpty() ? 0xffffffffu : p.paint[int(i)]; C.append(reinterpret_cast<const char *>(&c), 4); }
    };
    for (int k : pieces) {
        if (k < 0 || k >= m_pieces.size() || (m >= 0 && m_pieces[k].mat != m)) continue;
        const Piece &p = m_pieces[k];
        if (tile > 0) {                                                // every triangle gets the picture from the side it faces
            for (int t = 0; t + 2 < p.idx.size(); t += 3) {
                QVector3D q[3]; for (int c = 0; c < 3; ++c) { const int i = int(p.idx[t + c]) * 6; q[c] = QVector3D(p.v[i], p.v[i + 1], p.v[i + 2]); }
                const QVector3D n = QVector3D::crossProduct(q[1] - q[0], q[2] - q[0]); const float ax = qAbs(n.x()), ay = qAbs(n.y()), az = qAbs(n.z());
                for (int c = 0; c < 3; ++c) {
                    put(p, p.idx[t + c]);
                    float uv[2]; const float s = 1.f / float(tile);
                    if (ay >= ax && ay >= az) { uv[0] = q[c].x() * s; uv[1] = -q[c].z() * s; } else if (ax >= az) { uv[0] = q[c].z() * s; uv[1] = q[c].y() * s; } else { uv[0] = q[c].x() * s; uv[1] = q[c].y() * s; }
                    U.append(reinterpret_cast<const char *>(uv), 8);
                    const quint32 at = nv++; I.append(reinterpret_cast<const char *>(&at), 4); ++ni;
                }
            }
            continue;
        }
        const quint32 base = nv;
        for (quint32 i = 0; i < quint32(p.v.size() / 6); ++i) { put(p, i); if (mapped) { float uv[2] = { 0, 0 }; if (!p.uv.isEmpty()) { uv[0] = p.uv[int(i) * 2]; uv[1] = p.uv[int(i) * 2 + 1]; } U.append(reinterpret_cast<const char *>(uv), 8); } }
        nv += quint32(p.v.size() / 6);
        for (quint32 i : p.idx) { const quint32 j = base + i; I.append(reinterpret_cast<const char *>(&j), 4); }
        ni += quint32(p.idx.size());
    }
    QByteArray out(8, 0); std::memcpy(out.data(), &nv, 4); std::memcpy(out.data() + 4, &ni, 4);
    return out + V + I + C + U;
}

static QVector<int> ints(const QVariantList &l) { QVector<int> o; o.reserve(l.size()); for (const QVariant &v : l) o << v.toInt(); return o; }

void ModelDoc::build()
{
    const QVariantMap maps = m_state.value("maps").toMap();
    QVariantList now;
    for (const QVariant &v : m_state.value("parts").toList()) {
        const QVariantMap p = v.toMap(); const QVector<int> ps = ints(p.value("pieces").toList());
        QStringList mats; for (int k : ps) if (k >= 0 && k < m_pieces.size() && !mats.contains(m_mats[m_pieces[k].mat])) mats << m_mats[m_pieces[k].mat];
        QString sig = QString::number(qHashBits(ps.constData(), size_t(ps.size()) * sizeof(int))) + "/" + QString::number(ps.size());
        for (const QVariant &c : p.value("pivot").toList()) sig += "," + c.toString();
        for (const QString &m : mats) sig += "|" + m + ":" + maps.value(m).toMap().value("tile").toString();
        auto &had = m_built[p.value("uid").toString()];
        if (had.first != sig) {
            had.first = sig; had.second.clear();
            for (const QString &m : mats) {
                const QString f = m_work + "/live/" + QString::number(++m_serial) + "_" + m + ".bin";
                QFile out(f); if (out.open(QIODevice::WriteOnly)) out.write(bin(ps, vec(p.value("pivot")), m, maps.value(m).toMap().value("tile").toDouble()));
                had.second << QVariantMap{ { "file", f }, { "mat", m } };
            }
        }
        now << QVariant(had.second);
    }
    if (now != m_meshes) { m_meshes = now; emit meshesChanged(); }
}

QString ModelDoc::pieceFile(const QVariantList &pieces)
{
    if (pieces.isEmpty()) return {};
    QDir d(m_work + "/live"); for (const QString &old : d.entryList({ "pick*.bin" })) d.remove(old);
    const QString f = d.filePath("pick" + QString::number(++m_serial) + ".bin");
    QFile out(f); if (out.open(QIODevice::WriteOnly)) out.write(bin(ints(pieces), {}, QString(), 0));
    return f;
}

QVariantList ModelDoc::objects() const
{
    QVariantList out; QHash<QString, int> at; QList<QVariantList> ps; QStringList names;
    for (int i = 0; i < m_pieces.size(); ++i) { const QString &n = m_pieces[i].object; if (n.isEmpty()) continue; if (!at.contains(n)) { at[n] = names.size(); names << n; ps << QVariantList(); } ps[at[n]] << i; }
    for (int i = 0; i < names.size(); ++i) out << QVariantMap{ { "name", names[i] }, { "pieces", ps[i] } };
    return out;
}

QVariantMap ModelDoc::sizeOf(const QVariantList &pieces) const
{
    QVector3D lo(1e9f, 1e9f, 1e9f), hi = -lo; bool any = false;
    for (const QVariant &v : pieces) { const int k = v.toInt(); if (k < 0 || k >= m_pieces.size()) continue; any = true; for (int c = 0; c < 3; ++c) { lo[c] = qMin(lo[c], m_pieces[k].lo[c]); hi[c] = qMax(hi[c], m_pieces[k].hi[c]); } }
    if (!any) lo = hi = {};
    return { { "lo", arr(lo) }, { "hi", arr(hi) } };
}

// ---------------------------------------------------------------- picking and cutting
QVariantMap ModelDoc::pick(const QVector3D &from, const QVector3D &dir, const QVariantList &frames) const
{
    const QVariantList parts = m_state.value("parts").toList();
    float best = 1e9f; QVariantMap hit;
    for (int n = 0; n < parts.size() && n < frames.size(); ++n) {
        const QVariantMap f = frames[n].toMap(), p = parts[n].toMap();
        if (!f.value("shown", true).toBool()) continue;
        const QVariantList ql = f.value("q").toList(); const QQuaternion back = ql.size() == 4 ? QQuaternion(ql[0].toFloat(), ql[1].toFloat(), ql[2].toFloat(), ql[3].toFloat()).conjugated() : QQuaternion();
        const QVector3D s = vec(f.value("s"), { 1, 1, 1 }), piv = vec(p.value("pivot"));
        const QVector3D o = back.rotatedVector(from - vec(f.value("p"), piv)) / s + piv, d = back.rotatedVector(dir) / s;      // the same line on the model at rest: t is the same along it
        for (const QVariant &pv : p.value("pieces").toList()) {
            const int k = pv.toInt(); if (k < 0 || k >= m_pieces.size()) continue;
            const Piece &q = m_pieces[k]; float t0 = 0, t1 = best; bool in = true;
            for (int c = 0; c < 3 && in; ++c) { if (qAbs(d[c]) < 1e-9f) { in = o[c] >= q.lo[c] - 1e-4f && o[c] <= q.hi[c] + 1e-4f; continue; } float a = (q.lo[c] - 1e-4f - o[c]) / d[c], b = (q.hi[c] + 1e-4f - o[c]) / d[c]; if (a > b) std::swap(a, b); t0 = qMax(t0, a); t1 = qMin(t1, b); in = t0 <= t1; }
            if (!in) continue;
            const float *V = q.v.constData();
            for (int t = 0; t + 2 < q.idx.size(); t += 3) {
                const float *a = V + q.idx[t] * 6, *b = V + q.idx[t + 1] * 6, *c = V + q.idx[t + 2] * 6;
                const QVector3D A(a[0], a[1], a[2]), e1 = QVector3D(b[0], b[1], b[2]) - A, e2 = QVector3D(c[0], c[1], c[2]) - A, h = QVector3D::crossProduct(d, e2);
                const float det = QVector3D::dotProduct(e1, h); if (qAbs(det) < 1e-12f) continue;
                const QVector3D r = o - A; const float u = QVector3D::dotProduct(r, h) / det; if (u < 0 || u > 1) continue;
                const QVector3D w = QVector3D::crossProduct(r, e1); const float v = QVector3D::dotProduct(d, w) / det; if (v < 0 || u + v > 1) continue;
                const float at = QVector3D::dotProduct(e2, w) / det;
                if (at > 0.001f && at < best) { best = at; hit = { { "part", n }, { "piece", k }, { "at", arr(o + d * at) } }; }
            }
        }
    }
    return hit;
}

QVariantList ModelDoc::inBox(const QRectF &box, const QVector3D &cam, const QQuaternion &turn, qreal fov, const QSizeF &view, const QVariantList &frames) const
{
    QVariantList out; const QVariantList parts = m_state.value("parts").toList(); const QQuaternion back = turn.conjugated();
    const double f = view.height() / 2 / qTan(qDegreesToRadians(fov) / 2);
    for (int n = 0; n < parts.size() && n < frames.size(); ++n) {
        const QVariantMap fr = frames[n].toMap(), p = parts[n].toMap(); if (!fr.value("shown", true).toBool()) continue;
        const QVariantList ql = fr.value("q").toList(); const QQuaternion q = ql.size() == 4 ? QQuaternion(ql[0].toFloat(), ql[1].toFloat(), ql[2].toFloat(), ql[3].toFloat()) : QQuaternion();
        const QVector3D s = vec(fr.value("s"), { 1, 1, 1 }), piv = vec(p.value("pivot")), at = vec(fr.value("p"), piv);
        for (const QVariant &pv : p.value("pieces").toList()) {
            const int k = pv.toInt(); if (k < 0 || k >= m_pieces.size()) continue;
            const QVector3D c = back.rotatedVector(at + q.rotatedVector(((m_pieces[k].lo + m_pieces[k].hi) / 2 - piv) * s) - cam);
            if (c.z() > -0.01f) continue;
            if (box.contains(view.width() / 2 + c.x() / -c.z() * f, view.height() / 2 - c.y() / -c.z() * f)) out << k;
        }
    }
    return out;
}

QVariantList ModelDoc::cut(const QVariantList &pieces, int axis, double at)
{
    QVariantList below, above;
    for (const QVariant &v : pieces) {
        const int k = v.toInt(); if (k < 0 || k >= m_pieces.size()) continue;
        if (m_pieces[k].hi[axis] <= at + 1e-5) { below << k; continue; }
        if (m_pieces[k].lo[axis] >= at - 1e-5) { above << k; continue; }
        const Piece src = m_pieces[k]; Piece side[2]; QHash<quint32, quint32> num[2];
        for (Piece &p : side) { p.mat = src.mat; p.object = src.object; }
        auto put = [&](int s, quint32 i) { auto it = num[s].constFind(i); if (it != num[s].constEnd()) return *it; const quint32 j = quint32(side[s].v.size() / 6); num[s].insert(i, j);
            for (int c = 0; c < 6; ++c) side[s].v << src.v[int(i) * 6 + c]; if (!src.paint.isEmpty()) side[s].paint << src.paint[int(i)]; if (!src.uv.isEmpty()) side[s].uv << src.uv[int(i) * 2] << src.uv[int(i) * 2 + 1]; return j; };
        auto mid = [&](int s, quint32 a, quint32 b) { const float da = src.v[int(a) * 6 + axis] - float(at), db = src.v[int(b) * 6 + axis] - float(at), f = da / (da - db); const quint32 j = quint32(side[s].v.size() / 6);
            for (int c = 0; c < 6; ++c) side[s].v << src.v[int(a) * 6 + c] * (1 - f) + src.v[int(b) * 6 + c] * f; if (!src.paint.isEmpty()) side[s].paint << src.paint[int(f < .5f ? a : b)];
            if (!src.uv.isEmpty()) for (int c = 0; c < 2; ++c) side[s].uv << src.uv[int(a) * 2 + c] * (1 - f) + src.uv[int(b) * 2 + c] * f; return j; };
        for (int t = 0; t + 2 < src.idx.size(); t += 3) {
            quint32 q[3] = { src.idx[t], src.idx[t + 1], src.idx[t + 2] }; bool hi[3]; for (int c = 0; c < 3; ++c) hi[c] = src.v[int(q[c]) * 6 + axis] >= at;
            const int n = hi[0] + hi[1] + hi[2];
            if (n == 0 || n == 3) { const int s = n ? 1 : 0; for (quint32 i : q) { const quint32 j = put(s, i); side[s].idx << j; } continue; }
            int lone = 0; for (int c = 0; c < 3; ++c) if (hi[c] == (n == 1)) lone = c;
            const quint32 a = q[lone], b = q[(lone + 1) % 3], d = q[(lone + 2) % 3]; const int s = n == 1 ? 1 : 0, o = 1 - s;
            { const quint32 x = put(s, a), y = mid(s, a, b), z = mid(s, a, d); side[s].idx << x << y << z; }
            { const quint32 x = put(o, b), y = put(o, d), z = mid(o, a, b), w = mid(o, a, d); side[o].idx << z << x << y << z << y << w; }
        }
        for (int s = 0; s < 2; ++s) if (!side[s].idx.isEmpty()) { (s ? above : below) << int(m_pieces.size()); addPiece(std::move(side[s])); }
    }
    return { QVariant(below), QVariant(above) };
}

QVariantList ModelDoc::reshape(const QVariantList &pieces, const QVector3D &turnDeg, double scale, const QVector3D &move)
{
    const QQuaternion q = QQuaternion::fromEulerAngles(turnDeg); QVariantList out;
    for (const QVariant &v : pieces) {
        Piece p = m_pieces.value(v.toInt());
        for (int i = 0; i + 5 < p.v.size(); i += 6) { const QVector3D a = q.rotatedVector(QVector3D(p.v[i], p.v[i + 1], p.v[i + 2])) * float(scale) + move, n = q.rotatedVector(QVector3D(p.v[i + 3], p.v[i + 4], p.v[i + 5])); for (int c = 0; c < 3; ++c) { p.v[i + c] = a[c]; p.v[i + 3 + c] = n[c]; } }
        out << int(m_pieces.size()); addPiece(std::move(p));
    }
    return out;
}

// a texture from the materials folder on one of the model's materials. material: its record in Studio.assets.materials
QString ModelDoc::useTexture(const QString &mat, const QVariantMap &material, double)
{
    const QString pic = material.value("pic").toString(); if (pic.isEmpty()) return {};
    QDir().mkpath(m_work + "/tex");
    const QString name = "tex_" + mat + "_" + QString::number(++m_serial), to = m_work + "/tex/" + name;
    QImage c(pic); if (c.isNull()) return {};
    if (qMax(c.width(), c.height()) > 1024) c = c.scaled(1024, 1024, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    c.convertToFormat(QImage::Format_RGB32).save(to + ".jpg", "JPG", 88);
    const QString b = pic.chopped(QFileInfo(pic).suffix().size() + 1);
    const QImage n = QImage(b + "__n.jpg").convertToFormat(QImage::Format_RGB32), h = QImage(b + "__h.jpg").convertToFormat(QImage::Format_RGB32);
    if (!n.isNull() && h.size() == n.size()) {                         // the cards' pictures re-packed the way a 3D material wants them
        QImage nn(n.size(), QImage::Format_RGB32), rr(n.size(), QImage::Format_RGB32);
        for (int y = 0; y < n.height(); ++y) {
            const QRgb *a = reinterpret_cast<const QRgb *>(n.constScanLine(y)), *m = reinterpret_cast<const QRgb *>(h.constScanLine(y)); QRgb *o = reinterpret_cast<QRgb *>(nn.scanLine(y)), *r = reinterpret_cast<QRgb *>(rr.scanLine(y));
            for (int x = 0; x < n.width(); ++x) { const float nx = qRed(a[x]) / 127.5f - 1, ny = qGreen(a[x]) / 127.5f - 1, nz = std::sqrt(qMax(0.05f, 1 - nx * nx - ny * ny)); o[x] = qRgb(qRed(a[x]), qGreen(a[x]), int((nz + 1) * 127.5f)); r[x] = qRgb(255, qBlue(a[x]), qRed(m[x])); }
        }
        nn.save(to + "__n.jpg", "JPG", 94); rr.save(to + "__r.jpg", "JPG", 90);
    }
    return name + ".jpg";
}

QString ModelDoc::mapPath(const QString &f) const { const QString t = m_work + "/tex/" + f; return QFileInfo::exists(t) ? t : folder(m_kind, m_id) + "/" + f; }

// ---------------------------------------------------------------- saving
bool ModelDoc::hasBackup() const { return isOpen() && QFileInfo::exists(m_work + "/before/" + m_kind + "_" + m_id + "/model.json"); }

bool ModelDoc::write(const QString &dir)
{
    QDir().mkpath(dir);
    QVariantMap o = m_extra; const QVariantMap bx = o.take("~behaviour").toMap();
    o["name"] = m_state.value("name"); o["kind"] = m_kind; o["place"] = m_state.value("place"); o["edited"] = true;
    for (const char *k : { "spacing", "offset", "length" }) if (m_state.contains(k)) o[k] = m_state.value(k);
    QVariantMap maps = m_state.value("maps").toMap();
    QHash<QString, QByteArray> files; QVariantList ties, bparts; QVariantMap wheels; QStringList used;
    // a part has to come after the one it is fixed to
    QVariantList todo = m_state.value("parts").toList(), sorted; QStringList placed{ QString() };
    while (!todo.isEmpty()) { const int before = todo.size(); for (int i = 0; i < todo.size();) { const QVariantMap p = todo[i].toMap(); if (placed.contains(p.value("parent").toString())) { placed << p.value("name").toString(); sorted << p; todo.removeAt(i); } else ++i; } if (todo.size() == before) { for (const QVariant &v : todo) { QVariantMap p = v.toMap(); p["parent"] = ""; sorted << p; } break; } }
    for (const QVariant &v : sorted) {
        const QVariantMap p = v.toMap(); const QString role = p.value("role").toString(); QString g = role; QVector3D piv = vec(p.value("pivot"));
        if (role == "body") { g = m_kind == "model" ? "body" : "part"; piv = {}; }
        else if (role == "roof") piv = {};
        else if (role == "wheel") { g = "wheel" + p.value("wheel").toString(); wheels[p.value("wheel").toString()] = arr(piv); }
        else if (m_kind == "model") {
            g = "p" + QString::number(bparts.size());
            QVariantMap b{ { "name", p.value("name") }, { "group", g }, { "pivot", arr(piv) } };
            if (!p.value("parent").toString().isEmpty()) b["parent"] = p.value("parent");
            if (!p.value("does").toList().isEmpty()) b["does"] = p.value("does");
            for (const char *k : { "bend", "only" }) if (p.contains(k)) b[k] = p.value(k);
            bparts << b;
        } else { g = "tie" + QString::number(ties.size()); ties << QVariantMap{ { "name", p.value("name") }, { "group", g }, { "at", arr(piv) }, { "does", p.value("does") } }; }
        const QVector<int> ps = ints(p.value("pieces").toList()); QStringList mats;
        for (int k : ps) if (k >= 0 && k < m_pieces.size() && !mats.contains(m_mats[m_pieces[k].mat])) mats << m_mats[m_pieces[k].mat];
        for (const QString &m : mats) { files[g + "_" + m + ".bin"] = bin(ps, piv, m, maps.value(m).toMap().value("tile").toDouble()); if (!used.contains(m)) used << m; }
    }
    for (const QString &m : maps.keys()) if (!used.contains(m)) maps.remove(m);
    for (const char *k : { "colours", "rough", "metal", "glow", "alpha" }) if (!m_state.value(k).toMap().isEmpty()) o[k] = m_state.value(k);
    if (!maps.isEmpty()) o["maps"] = maps;
    if (!ties.isEmpty()) o["ties"] = ties;
    if (!wheels.isEmpty()) o["wheels"] = wheels;
    const QVariantMap whole = m_state.value("whole").toMap(); const bool w = !whole.value("does").toList().isEmpty();
    if (m_kind == "model" && (!bparts.isEmpty() || w || !m_state.value("states").toList().isEmpty())) {
        QVariantMap b = bx; b["parts"] = bparts; b["centre"] = m_state.value("centre");
        if (!m_state.value("states").toList().isEmpty()) b["states"] = m_state.value("states");
        if (!m_state.value("rules").toList().isEmpty()) b["rules"] = m_state.value("rules");
        if (w) b["whole"] = whole;
        o["behaviour"] = b;
    }
    bool ok = true;
    for (auto it = files.cbegin(); it != files.cend(); ++it) { QFile f(dir + "/" + it.key()); ok = f.open(QIODevice::WriteOnly) && f.write(it.value()) == it.value().size() && ok; }
    QStringList pics;
    for (const QVariant &m : maps) { const QString f = m.toMap().value("file").toString(), b = f.section('.', 0, -2), e = "." + f.section('.', -1); for (const char *k : { "", "__n", "__r" }) { const QString n = b + k + e; pics << n; const QString from = m_work + "/tex/" + n; if (QFileInfo::exists(from)) { QFile::remove(dir + "/" + n); ok = QFile::copy(from, dir + "/" + n) && ok; } else if (dir != folder(m_kind, m_id) && QFileInfo::exists(folder(m_kind, m_id) + "/" + n) && !QFileInfo::exists(dir + "/" + n)) QFile::copy(folder(m_kind, m_id) + "/" + n, dir + "/" + n); } }
    QFile j(dir + "/model.json");
    ok = ok && j.open(QIODevice::WriteOnly) && j.write(QJsonDocument(QJsonObject::fromVariantMap(o)).toJson()) > 0;
    j.close();
    if (ok) for (const QFileInfo &f : QDir(dir).entryInfoList({ "*.bin", "tex_*" }, QDir::Files)) if (!files.contains(f.fileName()) && !pics.contains(f.fileName())) QFile::remove(f.absoluteFilePath());      // parts it no longer has
    return ok;
}

bool ModelDoc::save()
{
    if (!isOpen()) return false;
    const QString dir = folder(m_kind, m_id), keep = m_work + "/before/" + m_kind + "_" + m_id;
    if (QFileInfo::exists(dir + "/model.json") && !QFileInfo::exists(keep + "/model.json") && !readJson(dir + "/model.json").value("edited").toBool()) copyDir(dir, keep);
    if (!write(dir)) { say(QStringLiteral("Cannot save it in ") + dir); return false; }
    m_savedAt = m_at;
    say(QStringLiteral("Saved ") + m_state.value("name").toString());
    emit changed(); emit saved();
    return true;
}

bool ModelDoc::saveAs(const QString &name)
{
    QString id; for (QChar c : name.trimmed().toLower()) id += c.isLetterOrNumber() ? c : QLatin1Char('_');
    if (id.isEmpty()) { say(QStringLiteral("Give it a name first")); return false; }
    if (QFileInfo::exists(folder(m_kind, id))) { say(QStringLiteral("There is already one called ") + name.trimmed()); return false; }
    QVariantMap s = m_state; s["name"] = name.trimmed(); m_state = s; m_past[m_at] = s;
    if (!write(folder(m_kind, id))) { say(QStringLiteral("Cannot save it")); return false; }
    m_id = id; m_savedAt = m_at;
    say(QStringLiteral("Saved ") + name.trimmed());
    emit changed(); emit saved();
    return true;
}

bool ModelDoc::putBack()
{
    if (!hasBackup()) return false;
    const QString dir = folder(m_kind, m_id), keep = m_work + "/before/" + m_kind + "_" + m_id, k = m_kind, i = m_id;
    for (const QFileInfo &f : QDir(dir).entryInfoList({ "*.bin", "tex_*", "model.json" }, QDir::Files)) QFile::remove(f.absoluteFilePath());
    if (!copyDir(keep, dir)) { say(QStringLiteral("Cannot put it back")); return false; }
    QDir(keep).removeRecursively();
    open(k, i); say(QStringLiteral("Back as it was before the Model editor")); emit saved();
    return true;
}

bool ModelDoc::remove(const QString &kind, const QString &id)
{
    const QString to = m_root + "/removed models/" + kind + "_" + id + "_" + QString::number(QDateTime::currentSecsSinceEpoch());
    QDir().mkpath(m_root + "/removed models");
    if (!QDir().rename(folder(kind, id), to)) { say(QStringLiteral("Cannot take it out")); return false; }
    if (m_kind == kind && m_id == id) close();
    say(QStringLiteral("Taken out. It is kept in the folder \"removed models\"")); emit saved();
    return true;
}

// ---------------------------------------------------------------- uploading
void ModelDoc::upload(const QString &kind)
{
#ifdef FDC2_HAVE_WIDGETS
    const QString f = QFileDialog::getOpenFileName(nullptr, QStringLiteral("Upload a 3D model"), QStandardPaths::writableLocation(QStandardPaths::DownloadLocation),
                                                   QStringLiteral("3D models (*.glb *.gltf *.obj *.stl *.fbx *.blend *.dae *.zip)"));
    if (!f.isEmpty()) uploadFile(kind, f);
#else
    Q_UNUSED(kind) say(QStringLiteral("No file picker here"));
#endif
}

static QString findBlender()
{
    QString b = QStandardPaths::findExecutable(QStringLiteral("blender"));
#ifdef Q_OS_WIN
    if (b.isEmpty())
        for (const QString &root : { qEnvironmentVariable("ProgramFiles"), qEnvironmentVariable("ProgramFiles(x86)") + "/Steam/steamapps/common", qEnvironmentVariable("LOCALAPPDATA") + "/Programs" }) {
            for (const QString &top : { root + "/Blender Foundation", root })
                for (const QFileInfo &d : QDir(top).entryInfoList({ "Blender*" }, QDir::Dirs, QDir::Name | QDir::Reversed))
                    if (QFileInfo::exists(d.absoluteFilePath() + "/blender.exe")) return d.absoluteFilePath() + "/blender.exe";
        }
#endif
    return b;
}

void ModelDoc::uploadFile(const QString &kind, const QString &file)
{
    if (m_busy) return;
    const QString in = m_work + "/in"; QDir(in).removeRecursively(); QDir().mkpath(in);
    QString id; for (QChar c : QFileInfo(file).completeBaseName().toLower()) id += c.isLetterOrNumber() ? c : QLatin1Char('_');
    const QString name = pretty(QFileInfo(file).completeBaseName()); const QString base = id;
    for (int i = 2; QFileInfo::exists(folder(kind, id)); ++i) id = base + "_" + QString::number(i);
    const QString script = in + "/convert.py", out = in + "/out"; QFile::copy(":/tools/glb_to_car_mesh.py", script); QFile::setPermissions(script, QFile::ReadOwner | QFile::WriteOwner);
    setBusy(true); say(QStringLiteral("Reading ") + QFileInfo(file).fileName() + QStringLiteral("\u2026"));
    auto run = [this](const QString &prog, const QStringList &args, std::function<void(int, QString, QString)> then) {
        auto *p = new QProcess(this);
        connect(p, &QProcess::errorOccurred, this, [p, then](QProcess::ProcessError e) { if (e == QProcess::FailedToStart) { p->deleteLater(); then(-1, {}, {}); } });
        connect(p, qOverload<int, QProcess::ExitStatus>(&QProcess::finished), this, [p, then](int code, QProcess::ExitStatus s) { const QString o = QString::fromUtf8(p->readAllStandardOutput()).trimmed(), e = QString::fromUtf8(p->readAllStandardError()).trimmed(); p->deleteLater(); then(s == QProcess::NormalExit ? code : 1, o, e); });
        p->start(prog, args);
    };
    auto fail = [this](const QString &why) { setBusy(false); say(QStringLiteral("Not added: ") + why); };
    auto convert = std::make_shared<std::function<void(QString, bool)>>();
    *convert = [=](const QString &src, bool tried) {
        run(m_python(), { script, src, out, "--kind", kind, "--model", name, "--objects" }, [=](int code, const QString &o, const QString &e) {
            if (code == 0) { finishUpload(kind, out, id, name); return; }
            if (code == -1 || e.contains("numpy")) { fail(
#ifdef Q_OS_WIN
                QStringLiteral("the 3D converter is missing. Run the FDC2 Studio installer again and tick \"3D model upload\""));
#else
                QStringLiteral("python3 is needed (sudo apt install python3 python3-numpy)"));
#endif
                return; }
            if (code == 3 && !tried) {                                 // FBX, Blender or Collada: Blender itself turns it into a .glb
                const QString b = findBlender(), from = o.section('\n', -1), glb = in + "/from_blender.glb", py = in + "/blend.py";
                if (b.isEmpty()) { fail(QFileInfo(from).suffix().toUpper() + QStringLiteral(" files need Blender on this PC (free, blender.org). Or download the GLB or OBJ version")); return; }
                QFile f(py); if (f.open(QIODevice::WriteOnly)) f.write("import bpy,sys\nsrc,dst=sys.argv[sys.argv.index('--')+1:][:2]\nl=src.lower()\nif not l.endswith('.blend'):\n    bpy.ops.wm.read_factory_settings(use_empty=True)\n    (bpy.ops.import_scene.fbx if l.endswith('.fbx') else bpy.ops.wm.collada_import)(filepath=src)\nelse: bpy.ops.wm.open_mainfile(filepath=src,load_ui=False,use_scripts=False)\nbpy.ops.export_scene.gltf(filepath=dst,export_format='GLB',export_yup=True,export_apply=True,export_animations=False)\n");
                f.close(); say(QStringLiteral("Blender is turning it into the right kind of file\u2026"));
                run(b, { "-b", "--factory-startup", "-noaudio", "--python", py, "--", from, glb }, [=](int, const QString &, const QString &) { if (QFileInfo::exists(glb)) (*convert)(glb, true); else fail(QStringLiteral("Blender could not read it. Try the GLB or OBJ version")); });
                return;
            }
            fail(e.isEmpty() ? QStringLiteral("it could not be read") : e.section('\n', -1));
        });
    };
    (*convert)(file, false);
}

// the pictures a model came with, made small enough for a car screen and all one kind: tex_<material>.jpg, and with bumps __n and __r
void ModelDoc::shrinkPictures(const QString &dir) const
{
    QJsonObject o = readJson(dir + "/model.json"), maps = o.value("maps").toObject(), out;
    auto get = [&](const QString &f, int side) {
        if (f.isEmpty()) return QImage();
        QImageReader r(dir + "/" + f); r.setAllocationLimit(1024); r.setDecideFormatFromContent(true); const QSize s = r.size();
        if (s.isValid() && qMax(s.width(), s.height()) > side) r.setScaledSize(s.scaled(side, side, Qt::KeepAspectRatio));
        QImage i = r.read(); QFile::remove(dir + "/" + f); return i;
    };
    for (auto it = maps.begin(); it != maps.end(); ++it) {
        const QJsonObject q = it.value().toObject(); const QImage c = get(q.value("file").toString(), 1024); QImage n = get(q.value("n").toString(), 512), r = get(q.value("r").toString(), 512);
        if (c.isNull()) continue;
        const bool see = c.hasAlphaChannel() && o.value("alpha").toObject().contains(it.key()); const QString b = "tex_" + it.key(), e = see ? ".png" : ".jpg";
        c.save(dir + "/" + b + e, nullptr, 88);
        const bool bumps = !n.isNull() || !r.isNull();
        if (bumps) {
            if (n.isNull()) { n = QImage(8, 8, QImage::Format_RGB32); n.fill(QColor(128, 128, 255)); }
            if (r.isNull()) { r = QImage(8, 8, QImage::Format_RGB32); r.fill(Qt::white); }
            n.convertToFormat(QImage::Format_RGB32).save(dir + "/" + b + "__n" + e, nullptr, 93); r.convertToFormat(QImage::Format_RGB32).save(dir + "/" + b + "__r" + e, nullptr, 90);
        }
        out[it.key()] = QJsonObject{ { "file", b + e }, { "bumps", bumps } };
    }
    if (maps.isEmpty()) return;
    o["maps"] = out; QFile f(dir + "/model.json"); if (f.open(QIODevice::WriteOnly)) f.write(QJsonDocument(o).toJson());
}

void ModelDoc::finishUpload(const QString &kind, const QString &dir, const QString &id, const QString &name)
{
    shrinkPictures(dir);
    const QString tex = m_work + "/tex"; QDir(tex).removeRecursively(); QDir().mkpath(tex);
    for (const QFileInfo &f : QDir(dir).entryInfoList({ "tex_*" }, QDir::Files)) QFile::copy(f.absoluteFilePath(), tex + "/" + f.fileName());
    m_id = "\n";
    const bool ok = open(kind, id);
    if (!ok) { m_id.clear(); emit changed(); setBusy(false); return; }
    // a file from somewhere else can be any size and stand anywhere: brought to a sensible size, stood on the ground in the middle
    QVariantMap s = m_state; QVariantList parts = s.value("parts").toList(), all;
    for (const QVariant &p : parts) all += p.toMap().value("pieces").toList();
    const QVariantMap z = sizeOf(all); const QVector3D lo = vec(z.value("lo")), hi = vec(z.value("hi")), d = hi - lo; const float big = qMax(d.x(), qMax(d.y(), d.z()));
    if (parts.size() == 1 && big > 0 && (kind == "model" || kind == "prop")) {
        const double k = big > 12 || big < 0.4f ? (d.y() > d.z() && d.y() > d.x() ? 2.0 : 4.0) / big : 1.0;
        QVariantMap b = parts[0].toMap(); const QVariantList was = b.value("pieces").toList();
        b["pieces"] = reshape(was, {}, k, QVector3D(-(lo.x() + hi.x()) / 2, -lo.y(), -(lo.z() + hi.z()) / 2) * float(k)); parts[0] = b; s["parts"] = parts;
    }
    s["name"] = name; m_state = s; m_past = { s }; m_at = 0; m_savedAt = -1;
    build(); say(name + QStringLiteral(" is in. Save it to keep it")); emit changed(); setBusy(false);
}
