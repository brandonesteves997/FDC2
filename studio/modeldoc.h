// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// The Model editor's model: every triangle of one model held in memory, sorted into loose pieces, and what the pieces have been
// made into (parts, what they do, colours). The window (ModelEditor.qml) keeps the settings as one plain object ("state") and hands
// it back changed; this class keeps the triangles, Undo, picking, cutting, and reads and writes the model's folder.
#include <QHash>
#include <QImage>
#include <QObject>
#include <QQuaternion>
#include <QVariantMap>
#include <QVector3D>
#include <QVector>
#include <functional>

class ModelDoc : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool isOpen READ isOpen NOTIFY changed)
    Q_PROPERTY(QString kind READ kind NOTIFY changed)          // model | ground | edging | prop | fx
    Q_PROPERTY(QString id READ id NOTIFY changed)              // its folder
    Q_PROPERTY(QVariantMap state READ state NOTIFY changed)    // name, parts, whole, colours, rough, metal, glow, alpha, maps, states, rules, place ...
    Q_PROPERTY(QVariantList meshes READ meshes NOTIFY meshesChanged)     // for each part: [{ file, mat }], ready to draw
    Q_PROPERTY(bool dirty READ dirty NOTIFY changed)
    Q_PROPERTY(bool canUndo READ canUndo NOTIFY changed)
    Q_PROPERTY(bool canRedo READ canRedo NOTIFY changed)
    Q_PROPERTY(int triangles READ triangles NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString message READ message NOTIFY messageChanged)       // the last thing that happened, in plain words
    Q_PROPERTY(bool hasBackup READ hasBackup NOTIFY changed)
public:
    ModelDoc(const QString &libRoot, const QString &workDir, std::function<QString()> python, QObject *parent = nullptr);
    void setRoot(const QString &r) { m_root = r; }
    bool isOpen() const { return !m_id.isEmpty(); }
    QString kind() const { return m_kind; }
    QString id() const { return m_id; }
    QVariantMap state() const { return m_state; }
    QVariantList meshes() const { return m_meshes; }
    bool dirty() const { return m_at != m_savedAt; }
    bool canUndo() const { return m_at > 0; }
    bool canRedo() const { return m_at + 1 < m_past.size(); }
    int triangles() const { return m_tris; }
    bool busy() const { return m_busy; }
    QString message() const { return m_message; }
    bool hasBackup() const;

    Q_INVOKABLE QVariantList list(const QString &kind) const;            // [{ id, name, pic, tris }]
    Q_INVOKABLE QVariantMap atRest(const QString &kind, const QString &id) const;
    Q_INVOKABLE bool open(const QString &kind, const QString &id);
    Q_INVOKABLE void close();
    Q_INVOKABLE void upload(const QString &kind);                        // pick a file, bring it in, open it
    Q_INVOKABLE void uploadFile(const QString &kind, const QString &file);
    Q_INVOKABLE bool save();
    Q_INVOKABLE bool saveAs(const QString &name);
    Q_INVOKABLE bool putBack();                                          // as it was before the editor first changed it
    Q_INVOKABLE bool remove(const QString &kind, const QString &id);     // into the folder's "removed" (nothing is deleted)
    Q_INVOKABLE void change(const QVariantMap &state);                   // one Undo step
    Q_INVOKABLE void changeLive(const QVariantMap &state);               // while a slider moves: shown, not yet an Undo step
    Q_INVOKABLE void undo();
    Q_INVOKABLE void redo();
    // picking. frames: for each part { p: [x,y,z], q: [w,x,y,z], s: [x,y,z], shown } as it is drawn now
    Q_INVOKABLE QVariantMap pick(const QVector3D &from, const QVector3D &dir, const QVariantList &frames) const;     // { part, piece, at (on the model at rest) } or {}
    Q_INVOKABLE QVariantList inBox(const QRectF &box, const QVector3D &cam, const QQuaternion &turn, qreal fov, const QSizeF &view, const QVariantList &frames) const;
    Q_INVOKABLE QVariantList cut(const QVariantList &pieces, int axis, double at);          // [pieces below, pieces above]
    Q_INVOKABLE QVariantList reshape(const QVariantList &pieces, const QVector3D &turnDeg, double scale, const QVector3D &move);    // new pieces, same order
    Q_INVOKABLE QVariantMap sizeOf(const QVariantList &pieces) const;                       // { lo: [x,y,z], hi: [x,y,z] }
    Q_INVOKABLE QString pieceFile(const QVariantList &pieces);                               // drawn on their own (what is picked now)
    Q_INVOKABLE QVariantList objects() const;                            // [{ name, pieces }]: the objects the uploaded file was made of
    Q_INVOKABLE QString useTexture(const QString &mat, const QVariantMap &material, double tile);     // a texture from the materials folder on a material: its file name
    Q_INVOKABLE QString mapPath(const QString &file) const;              // where a texture's picture is now
    Q_INVOKABLE void savePicture(const QString &kind, const QString &id, const QImage &img);           // its picture in the list
    Q_INVOKABLE QString pictureFor(const QString &kind, const QString &id) const;
signals:
    void changed();
    void meshesChanged();
    void busyChanged();
    void messageChanged();
    void saved();                                                        // the model lists have to be read again
private:
    struct Piece { QVector<float> v; QVector<quint32> idx; QVector<quint32> paint; QVector<float> uv; int mat = 0; QString object; QVector3D lo, hi; };   // v: position + normal
    QString folder(const QString &kind, const QString &id) const { return m_root + "/widgets/models/" + kind + "/" + id; }
    void say(const QString &t) { m_message = t; emit messageChanged(); }
    void setBusy(bool b) { if (b != m_busy) { m_busy = b; emit busyChanged(); } }
    int material(const QString &m) { int i = m_mats.indexOf(m); if (i < 0) { i = m_mats.size(); m_mats << m; } return i; }
    QVariantList readBin(const QString &file, const QString &mat, const QVector3D &shift, const QString &object);
    void addPiece(Piece p);
    void build();
    QByteArray bin(const QVector<int> &pieces, const QVector3D &pivot, const QString &mat, double tile) const;
    bool write(const QString &dir);
    void finishUpload(const QString &kind, const QString &dir, const QString &id, const QString &name);
    void shrinkPictures(const QString &dir) const;
    QString m_root, m_work, m_kind, m_id, m_message;
    std::function<QString()> m_python;
    QVariantMap m_state, m_extra;                                        // m_extra: what else its model.json says, kept as it is
    QVector<Piece> m_pieces;
    QStringList m_mats;
    QVariantList m_meshes;
    QHash<QString, QPair<QString, QVariantList>> m_built;                // for each part: what its drawing was made from, and the files
    QList<QVariantMap> m_past;
    int m_at = 0, m_savedAt = 0, m_tris = 0, m_serial = 0;
    bool m_busy = false;
};
