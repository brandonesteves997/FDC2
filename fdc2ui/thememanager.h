// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
#include <QColor>
#include <QHash>
#include <QJsonObject>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantMap>
#include <QTimer>
#include <QElapsedTimer>

class VehicleState;
class Config;

// Picks the active look (theme) of the whole screen:
//   - normal driving: config "theme" (the user's choice, changed with the THEME
//     button in the header; default ember)
//   - Sport flag from PT-CAN 0x545 (read-only): config "sport_theme"
//     (default "sport_red"), reverting automatically when the flag clears
//   - night (I-Bus dimmer > 0): a theme may name a "night_theme" (light themes do,
//     so the screen never glares at night); otherwise backlight = BMW amber #FF6B00
// A theme is a FOLDER in the themes folder (config "themes_path", default
// <dataDir>/themes):   <themes>/<key>/theme.json   plus optional graphics
//   <key>/dials/<gauge>.svg   and   <key>/needles/<gauge>.svg
// Your own copies go in <themes>/saved themes/<key>/. Missing built-in themes are
// created from the built-in copies. Older flat files (<themes>/<key>.json) still
// load. Missing fields fall back to the classic dark look. Anything a theme does
// not supply (colour, dial or needle graphic) falls back to the built-in drawing.
// See THEME_SPEC.txt in the themes folder. Fields (all colours are "#RRGGBB" or "#AARRGGBB"):
//   name accent needle backlight text dim_text shift_light light night_theme
//   bg bg2 card card_border shadow track button panel viewport on_accent good radius
// STEP 18: the colours the screen really shows now come from the ACTIVE THEME (a layout file with
// a "theme" block, see LayoutManager). The folders above are COLOUR PRESETS to copy from, and they
// still supply the dial / needle / info graphics. Colour roles have meaningful names (Material /
// iOS style): background, surface, primary, secondary, text, needle, scale_marks, red_zone, ...
// The old key names (bg, card, accent ...) are still read, and the old Theme.* QML names still work.
class ThemeManager : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString name READ name NOTIFY changed)
    Q_PROPERTY(QString choiceName READ choiceName NOTIFY changed)   // the user's chosen theme (not Sport/night)
    Q_PROPERTY(QColor accent READ accent NOTIFY changed)
    Q_PROPERTY(QColor needle READ needle NOTIFY changed)
    Q_PROPERTY(QColor backlight READ backlight NOTIFY changed)
    Q_PROPERTY(QColor text READ text NOTIFY changed)
    Q_PROPERTY(QColor dimText READ dimText NOTIFY changed)
    Q_PROPERTY(QColor bg READ bg NOTIFY changed)
    Q_PROPERTY(QColor bg2 READ bg2 NOTIFY changed)
    Q_PROPERTY(QColor card READ card NOTIFY changed)
    Q_PROPERTY(QColor cardBorder READ cardBorder NOTIFY changed)
    Q_PROPERTY(QColor shadow READ shadow NOTIFY changed)
    Q_PROPERTY(QColor track READ track NOTIFY changed)
    Q_PROPERTY(QColor button READ button NOTIFY changed)
    Q_PROPERTY(QColor panel READ panel NOTIFY changed)
    Q_PROPERTY(QColor viewport READ viewport NOTIFY changed)
    Q_PROPERTY(QColor onAccent READ onAccent NOTIFY changed)
    Q_PROPERTY(QColor good READ good NOTIFY changed)
    // ---- step 18 colour roles ----
    Q_PROPERTY(QColor secondary READ secondary NOTIFY changed)
    Q_PROPERTY(QColor icon READ icon NOTIFY changed)
    Q_PROPERTY(QColor scaleMarks READ scaleMarks NOTIFY changed)
    Q_PROPERTY(QColor redZone READ redZone NOTIFY changed)
    Q_PROPERTY(QColor warningZone READ warningZone NOTIFY changed)
    Q_PROPERTY(QColor warning READ warningColor NOTIFY changed)
    Q_PROPERTY(QColor error READ errorColor NOTIFY changed)
    Q_PROPERTY(QColor info READ infoColor NOTIFY changed)
    Q_PROPERTY(QColor carLines READ carLines NOTIFY changed)
    Q_PROPERTY(QColor carHighlight READ carHighlight NOTIFY changed)
    Q_PROPERTY(QColor lampOff READ lampOff NOTIFY changed)
    Q_PROPERTY(QColor carplayFrame READ carplayFrame NOTIFY changed)
    Q_PROPERTY(QColor roofPanel READ roofPanel NOTIFY changed)
    Q_PROPERTY(QColor scrim READ veil NOTIFY changed)
    Q_PROPERTY(QColor needleHub READ needleHub NOTIFY changed)
    Q_PROPERTY(QColor infill READ infill NOTIFY changed)
    Q_PROPERTY(QColor gaugeLabels READ gaugeLabels NOTIFY changed)
    Q_PROPERTY(QColor carRoof READ carRoof NOTIFY changed)
    Q_PROPERTY(QColor carWheels READ carWheels NOTIFY changed)
    Q_PROPERTY(QColor carFault READ carFault NOTIFY changed)
    Q_PROPERTY(QColor carGlass READ carGlass NOTIFY changed)
    Q_PROPERTY(QColor carPaint READ carPaint NOTIFY changed)
    Q_PROPERTY(QColor solidPaint READ solidPaint NOTIFY changed)
    Q_PROPERTY(QColor solidRoof READ solidRoof NOTIFY changed)
    Q_PROPERTY(QColor solidWheels READ solidWheels NOTIFY changed)
    Q_PROPERTY(QColor solidTyres READ solidTyres NOTIFY changed)
    Q_PROPERTY(QColor solidBrakes READ solidBrakes NOTIFY changed)
    Q_PROPERTY(QColor solidGlass READ solidGlass NOTIFY changed)
    Q_PROPERTY(QColor solidInterior READ solidInterior NOTIFY changed)
    Q_PROPERTY(QColor solidSeats READ solidSeats NOTIFY changed)
    Q_PROPERTY(QColor solidTrim READ solidTrim NOTIFY changed)
    Q_PROPERTY(QColor solidChrome READ solidChrome NOTIFY changed)
    Q_PROPERTY(QColor solidExhaust READ solidExhaust NOTIFY changed)
    Q_PROPERTY(QColor solidMirrors READ solidMirrors NOTIFY changed)
    Q_PROPERTY(QColor carInk READ carInk NOTIFY changed)
    Q_PROPERTY(QColor roadMarks READ roadMarks NOTIFY changed)
    Q_PROPERTY(QColor carHeadlights READ carHeadlights NOTIFY changed)
    Q_PROPERTY(QColor carTaillights READ carTaillights NOTIFY changed)
    Q_PROPERTY(QColor carSignal READ carSignal NOTIFY changed)
    Q_PROPERTY(QColor carHighbeam READ carHighbeam NOTIFY changed)
    Q_PROPERTY(QColor carReverse READ carReverse NOTIFY changed)
    Q_PROPERTY(QColor lampSignal READ lampSignal NOTIFY changed)
    Q_PROPERTY(QColor lampBeam READ lampBeam NOTIFY changed)
    Q_PROPERTY(QColor lampHigh READ lampHigh NOTIFY changed)
    Q_PROPERTY(QColor lampAlert READ lampAlert NOTIFY changed)
    Q_PROPERTY(QColor lampInfo READ lampInfo NOTIFY changed)
    Q_PROPERTY(bool editCanDelete READ editCanDelete NOTIFY editingChanged)
    Q_PROPERTY(QColor outline READ outline NOTIFY changed)
    Q_PROPERTY(QColor veil READ veil NOTIFY changed)
    Q_PROPERTY(qreal radius READ radius NOTIFY changed)
    Q_PROPERTY(bool light READ light NOTIFY changed)
    Q_PROPERTY(bool shiftLight READ shiftLight NOTIFY changed)
    Q_PROPERTY(bool night READ night NOTIFY changed)
    Q_PROPERTY(qreal sweep READ sweep NOTIFY sweepChanged)          // 0..1 while the Sport "sweep" runs, -1 otherwise
    Q_PROPERTY(bool sportActive READ sportActive NOTIFY changed)
    Q_PROPERTY(bool sportPreview READ sportPreview NOTIFY changed)   // menu "Preview Sport" is on
    Q_PROPERTY(QVariantMap dials READ dials NOTIFY changed)        // gauge name or "default" -> SVG url
    Q_PROPERTY(QVariantMap needles READ needles NOTIFY changed)
    Q_PROPERTY(QVariantMap fonts READ fonts NOTIFY changed)        // the theme's own lettering (fonts/ folder): name -> family
    Q_PROPERTY(QVariantMap pictures READ pictures NOTIFY changed)  // S3g: Picture items' files (pictures/ folder), by name
    Q_PROPERTY(QColor dialText READ dialText NOTIFY changed)       // the numbers on gauges (own colour, default = needle)
    Q_PROPERTY(bool outlines READ outlines NOTIFY changed)         // thin line round cards / centre viewport
    Q_PROPERTY(QVariantMap infoArt READ infoArt NOTIFY changed)    // "clock" / "obc" / "default" -> picture url (info/ folder)
    Q_PROPERTY(QString clockStyle READ clockStyle NOTIFY changed)  // stacked | big | inline
    // S3g: a picture behind the whole screen (Colours > Background): its name, its file and how it sits
    Q_PROPERTY(QString bgPicture READ bgPicture NOTIFY changed)
    Q_PROPERTY(QString bgPictureUrl READ bgPictureUrl NOTIFY changed)
    Q_PROPERTY(QVariantMap bgPicPlace READ bgPicPlace NOTIFY changed)
    Q_PROPERTY(QString obcStyle READ obcStyle NOTIFY changed)      // list | columns
    Q_PROPERTY(bool editing READ editing NOTIFY editingChanged)           // colour editor is open
    Q_PROPERTY(bool editIsSaved READ editIsSaved NOTIFY editingChanged)   // editing a preset that can be overwritten
    Q_PROPERTY(bool editIsNew READ editIsNew NOTIFY editingChanged)       // starting a brand-new preset
    // S2: icon and button style pack, part of the theme (look.icon_pack; older themes use the config value)
    Q_PROPERTY(QString iconPack READ iconPack NOTIFY changed)

public:
    ThemeManager(VehicleState *vehicle, Config *config, QObject *parent = nullptr);

    // everything the screen needs to know about one look
    struct Look {
        QString name = "BMW Amber";
        QColor accent{"#FF6B00"}, needle{"#FF6B00"}, backlight{"#FF6B00"};
        QColor text{"#FFFFFF"}, dimText;
        QColor bg{"#101010"}, bg2;                    // bg2 invalid = derived from backlight
        QColor card{"#14FFFFFF"}, cardBorder{"#22FFFFFF"}, shadow{"#00000000"};
        QColor track{"#363636"}, button{"#262626"}, panel{"#E6101010"}, viewport{"#0B0B0B"};
        QColor onAccent{"#000000"}, good{"#40FF40"}, outline, veil;
        QColor secondary, icon, scaleMarks;            // step 18 roles (defaults filled in lookFrom)
        QColor redZone{"#FF2020"}, warningZone{"#FFB000"}, warning{"#FFB000"}, error{"#FF2020"}, info{"#4080FF"};
        QColor carLines, carHighlight{"#FFB000"}, lampOff, carplayFrame{"#05070B"}, roofPanel;
        QColor needleHub, infill, gaugeLabels, carRoof, carWheels, carFault, carGlass, carHeadlights, carTaillights, carSignal, carHighbeam, carReverse, lampSignal, lampBeam, lampHigh, lampAlert, lampInfo;       // step 18o roles (defaults filled in lookFrom)
        QString nightTheme;
        qreal radius = 1.0;
        bool light = false, shift = false;
        QVariantMap dials, needles;                   // graphics found in the theme folder
        QVariantMap pictures;                         // S3g: pictures/ (Picture items)
        QVariantMap fonts;                            // lettering the theme brings: its name -> the family it was loaded as
        QVariantMap infoArt;                          // pictures from the theme's info/ folder
        QColor dialText;                              // invalid = same as needle
        bool outlines = true;
        QString clockStyle = "stacked", obcStyle = "list";
        QString bgPicture;                            // S3g
        QVariantMap bgPicPlace;
        QColor carPaint, carInk, roadMarks;
        QColor solidPaint, solidRoof, solidWheels, solidTyres, solidBrakes, solidGlass, solidInterior, solidSeats, solidTrim, solidChrome, solidExhaust, solidMirrors;
    };

    QString name() const { return m.name; }
    QString choiceName() const { return m_choiceName; }
    QColor accent() const { return m.accent; }
    QColor needle() const { return m.needle; }
    QColor backlight() const { return m.backlight; }
    QColor text() const { return m.text; }
    QColor dimText() const { return m.dimText; }
    QColor bg() const { return m.bg; }
    QColor bg2() const { return m.bg2; }
    QColor card() const { return m.card; }
    QColor cardBorder() const { return m.cardBorder; }
    QColor shadow() const { return m.shadow; }
    QColor track() const { return m.track; }
    QColor button() const { return m.button; }
    QColor panel() const { return m.panel; }
    QColor viewport() const { return m.viewport; }
    QColor onAccent() const { return m.onAccent; }
    QColor good() const { return m.good; }
    QColor secondary() const { return m.secondary; }
    QColor icon() const { return m.icon; }
    QColor scaleMarks() const { return m.scaleMarks; }
    QColor redZone() const { return m.redZone; }
    QColor warningZone() const { return m.warningZone; }
    QColor warningColor() const { return m.warning; }
    QColor errorColor() const { return m.error; }
    QColor infoColor() const { return m.info; }
    QColor carLines() const { return m.carLines; }
    QColor carHighlight() const { return m.carHighlight; }
    QColor lampOff() const { return m.lampOff; }
    QColor carplayFrame() const { return m.carplayFrame; }
    QColor roofPanel() const { return m.roofPanel; }
    bool editCanDelete() const { return m_editing && m_editKey.startsWith("saved themes/"); }
    QColor outline() const { return m.outline; }
    QColor veil() const { return m.veil; }
    qreal radius() const { return m.radius; }
    bool light() const { return m.light; }
    bool shiftLight() const { return m.shift; }
    QColor needleHub() const { return m.needleHub; }
    QColor infill() const { return m.infill; }
    QColor gaugeLabels() const { return m.gaugeLabels; }
    QColor carRoof() const { return m.carRoof; }
    QColor carWheels() const { return m.carWheels; }
    QColor carFault() const { return m.carFault; }
    QColor carGlass() const { return m.carGlass; }
    QColor carPaint() const { return m.carPaint; }
    QColor solidPaint() const { return m.solidPaint; }
    QColor solidRoof() const { return m.solidRoof; }
    QColor solidWheels() const { return m.solidWheels; }
    QColor solidTyres() const { return m.solidTyres; }
    QColor solidBrakes() const { return m.solidBrakes; }
    QColor solidGlass() const { return m.solidGlass; }
    QColor solidInterior() const { return m.solidInterior; }
    QColor solidSeats() const { return m.solidSeats; }
    QColor solidTrim() const { return m.solidTrim; }
    QColor solidChrome() const { return m.solidChrome; }
    QColor solidExhaust() const { return m.solidExhaust; }
    QColor solidMirrors() const { return m.solidMirrors; }
    QColor carInk() const { return m.carInk; }
    QColor roadMarks() const { return m.roadMarks; }
    QColor carHeadlights() const { return m.carHeadlights; }
    QColor carTaillights() const { return m.carTaillights; }
    QColor carSignal() const { return m.carSignal; }
    QColor carHighbeam() const { return m.carHighbeam; }
    QColor carReverse() const { return m.carReverse; }
    QColor lampSignal() const { return m.lampSignal; }
    QColor lampBeam() const { return m.lampBeam; }
    QColor lampHigh() const { return m.lampHigh; }
    QColor lampAlert() const { return m.lampAlert; }
    QColor lampInfo() const { return m.lampInfo; }
    Q_INVOKABLE QVariantList clusterParts() const;                  // [{key,label,items:[{key,label,family}]}]
    Q_INVOKABLE QVariantList clusterFamilies() const;               // the 20 ready-made designs [{key,label,family}]
    Q_INVOKABLE QVariantList clusterGroups() const;                 // the 8 style families [{key,label}]
    Q_INVOKABLE QVariantMap clusterDesign(const QString &design) const;   // a ready-made design: colours preset + parts
    bool sportPreview() const { return m_previewSport; }
    Q_INVOKABLE void setSportPreview(bool on);       // show the Sport look without the car being in Sport
    bool night() const { return m_night; }
    QString iconPack() const;
    bool sportActive() const { return m_sport; }
    qreal sweep() const { return m_sweep; }
    QVariantMap dials() const { return m.dials; }
    QVariantMap needles() const { return m.needles; }
    QVariantMap pictures() const { return m.pictures; }
    QVariantMap fonts() const { return m.fonts; }

    Q_INVOKABLE void cycle();                         // next theme in the list (quick tap-through)
    QColor dialText() const { return m.dialText; }
    bool outlines() const { return m.outlines; }
    QVariantMap infoArt() const { return m.infoArt; }
    QString clockStyle() const { return m.clockStyle; }
    QString bgPicture() const { return m.bgPicture; }
    QString bgPictureUrl() const { return m.bgPicture.isEmpty() ? QString() : m.pictures.value(m.bgPicture).toString(); }
    QVariantMap bgPicPlace() const { return m.bgPicPlace; }
    QString obcStyle() const { return m.obcStyle; }
    bool editing() const { return m_editing; }
    bool editIsSaved() const { return m_editing && !m_editNew; }   // SAVE works on every preset, built-in ones too; a NEW preset only has SAVE NEW
    bool editIsNew() const { return m_editing && m_editNew; }

    // ---- colour editor (works on a draft copy of the chosen theme; the whole screen previews it live) ----
    Q_INVOKABLE void startEdit();                                   // open the editor on the chosen theme
    Q_INVOKABLE QVariantMap editColor(const QString &key);          // h, s, v, a (all 0..1) of one colour
    Q_INVOKABLE void setEditColor(const QString &key, qreal h, qreal s, qreal v, qreal a);
    Q_INVOKABLE void setEditRadius(qreal r);                        // 0..3
    Q_INVOKABLE void setEditOutlines(bool on);
    Q_INVOKABLE void setEditClockStyle(const QString &style);       // stacked | big | inline
    Q_INVOKABLE void setEditObcStyle(const QString &style);         // list | columns
    Q_INVOKABLE void setEditBgPicture(const QString &name, const QVariantMap &place);   // S3g
    Q_INVOKABLE bool saveEdit();                                    // overwrite (only for "saved themes")
    Q_INVOKABLE QVariantList editRows() const;                      // every editable colour: key, label, group
    Q_INVOKABLE QColor editValue(const QString &key) const;         // its colour as shown now
    Q_INVOKABLE void startEditNew();                                // start a NEW preset from the current colours
    Q_INVOKABLE void startEditPreset(const QString &key);           // edit a colour preset itself
    Q_INVOKABLE void deletePreset(const QString &key);              // saved presets only
    Q_INVOKABLE bool saveEditAsNew(const QString &wanted = QString());                               // new folder in "saved themes", becomes the chosen theme
    Q_INVOKABLE void cancelEdit();
    Q_INVOKABLE void deleteEdited();                                // delete the saved theme being edited

    // ---- step 18: the active Theme (a layout file with a "theme" block) feeds the colours ----
    // A theme block:  { "preset": key, "graphics": folder key, "night_tint": "auto",
    //                  "colours": { role: "#RRGGBB", ... }, "look": { radius, outlines, shift_light, ... } }
    void setLayoutTheme(const QJsonObject &block, const QString &name);   // LayoutManager calls this
    QJsonObject presetTheme(const QString &key);                          // a colour preset as a theme block
    // S2 (FDC2 Studio): change one look setting of the active theme (e.g. "icon_pack"); stored like a colour edit
    Q_INVOKABLE void setLookValue(const QString &key, const QVariant &value);
    Q_INVOKABLE QVariantList themeList();             // pick list: key, name, accent, bg, saved, current
    Q_INVOKABLE QVariantMap presetColors(const QString &key);   // a preset's main colours, for per-widget colours
    Q_INVOKABLE QVariantList sportThemeList();        // same list (includes the built-in Sport theme); "current" = sport theme
    Q_INVOKABLE void selectSport(const QString &key); // choose the theme Sport mode switches to
    Q_INVOKABLE QString themeName(const QString &key);
    Q_INVOKABLE void select(const QString &key);      // choose a theme from the pick list

signals:
    void changed();
    void sweepChanged();
    void editingChanged();
    void presetPicked(const QString &key);                         // user picked a colour preset: copy it into the active theme
    void colourEdited(const QJsonObject &block, const QString &presetKey);   // editor saved: store in the active theme

private:
    void update();
    void load(const QString &file);
    Look lookFrom(const QJsonObject &o, const QString &name, const QString &folder) const;
    QJsonObject blockFromLook(const Look &L) const;
    QJsonObject flatFromBlock(const QJsonObject &block) const;
    QJsonObject blockFromFlat(const QJsonObject &flat) const;
    void seedDefaults();
    QStringList keys(bool withSport = false);   // themes the pick list / THEME cycle uses
    QVariantList buildList(const QStringList &keys, const QString &current);
    QJsonObject info(const QString &key);
    QVariantMap scanGraphics(const QString &folder, const QString &sub) const;
    QVariantMap scanFonts(const QString &folder) const;
    QVariantMap scanInfo(const QString &folder) const;
    QColor fieldColor(const QString &key) const;
    void refreshDraft();
    void finishEdit();
    bool writeTheme(const QString &folder, const QJsonObject &obj);

    VehicleState *m_v;
    Config *m_cfg;
    QTimer m_timer;
    QHash<QString, QJsonObject> m_cache;
    QHash<QString, QString> m_folders;   // theme key -> its folder (empty for flat/built-in)
    QString m_loaded;                 // theme file currently loaded
    QString m_stateKey;               // what the published look was built from
    QString m_choiceName = "BMW Amber";
    Look m_base;                      // as loaded from the file
    Look m;                           // as shown (night / derived colours applied)
    // Sport colour transition (blend from the old look to the new one)
    static Look blend(const Look &a, const Look &b, qreal t);
    void startFade(const Look &from, const QString &mode, bool entering);
    void fadeTick();
    QTimer m_fadeTimer;
    QElapsedTimer m_fadeClock;
    Look m_from, m_to;
    QString m_fadeMode;
    int m_fadeMs = 900;
    qreal m_sweep = -1;
    bool m_fadeReady = false;         // false until the first look has been published
    bool m_night = false, m_sport = false;
    bool m_previewSport = false;
    bool m_editing = false;
    QString m_editKey;                // theme being edited
    bool m_editNew = false;           // the draft is a new preset (only SAVE NEW applies)
    QJsonObject m_draft;              // its working copy (shown as the hidden theme "__draft__")
    QJsonObject m_layoutBlock;        // the active theme block handed over by LayoutManager
    bool m_haveLayout = false;        // false until the first block arrives (then the old config "theme" is used)
    bool m_haveLayoutNight = false;   // S2: the theme brings its own night palette ("night_colours", from palettes.json)
};
