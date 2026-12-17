#pragma once
// Android step 2: the CarPlay widget's box as a window for other apps (Maps, Spotify ...), and the screen shape.
// Published to QML as "Apps". On the desktop (head unit OS and Studio) `available` is false and nothing here does
// anything, so the CarPlay widget keeps its usual placeholder.
//
// Settings live in <dataDir>/android.json:
//   screen_profile, screen_w, screen_h   the shape the cluster keeps (black bars on other screens); 0 = fill the screen
//   box_app {pkg, cls, label, icon}      the app last opened in the box
//   car_data                             where the car data comes from: "can" (CAN bus) or "obd" (OBD-II)

#include <QObject>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

class AppLauncher : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool available READ available CONSTANT)            // true on Android only
    Q_PROPERTY(bool freeform READ freeform NOTIFY appsChanged)     // the device can show apps in floating windows
    Q_PROPERTY(QVariantList apps READ apps NOTIFY appsChanged)     // [{pkg, cls, label, icon (file path)}]
    Q_PROPERTY(QVariantMap boxApp READ boxApp NOTIFY boxAppChanged) // the app in the box ({} = none yet)
    Q_PROPERTY(QString lastError READ lastError NOTIFY boxAppChanged)
    Q_PROPERTY(QString screenProfile READ screenProfile NOTIFY screenChanged)
    Q_PROPERTY(int screenW READ screenW NOTIFY screenChanged)
    Q_PROPERTY(int screenH READ screenH NOTIFY screenChanged)
    Q_PROPERTY(QString carData READ carData NOTIFY carDataChanged)   // "can" | "obd"

public:
    explicit AppLauncher(const QString &dataDir, QObject *parent = nullptr);

    bool available() const;
    bool freeform() const { return m_freeform; }
    QVariantList apps() const { return m_apps; }
    QVariantMap boxApp() const { return m_box; }
    QString lastError() const { return m_error; }
    QString screenProfile() const { return m_profile; }
    int screenW() const { return m_w; }
    int screenH() const { return m_h; }
    QString carData() const { return m_carData; }

    Q_INVOKABLE void refresh();                                    // re-reads the installed apps
    // Opens the app in a window at x, y, w, h (screen pixels) and remembers it as the box's app.
    Q_INVOKABLE bool open(const QVariantMap &app, int x, int y, int w, int h);
    Q_INVOKABLE void forgetBoxApp();
    // id "" = fill the screen (no black bars)
    Q_INVOKABLE void setScreenShape(const QString &id, int w, int h);
    Q_INVOKABLE void setCarData(const QString &source);              // "can" | "obd"
    // Opens the head unit's own home screen (the launcher FDC2 replaced). Returns "" or the error text.
    Q_INVOKABLE QString exitToHeadUnit();
    // The CarPlay box on screen, in screen pixels (AppBox.qml keeps it up to date). Used by openBluetooth().
    Q_INVOKABLE void setBoxRect(int x, int y, int w, int h);
    // Android's Bluetooth settings in the box (full screen when the theme has no CarPlay box). "" or the error text.
    Q_INVOKABLE QString openBluetooth();

signals:
    void appsChanged();
    void boxAppChanged();
    void screenChanged();
    void carDataChanged();

private:
    void load();
    void save() const;

    QString m_file;
    QVariantList m_apps;
    QVariantMap m_box;
    QString m_error, m_profile, m_carData = "can";
    int m_w = 0, m_h = 0;
    int m_bx = 0, m_by = 0, m_bw = 0, m_bh = 0;   // the box on screen
    bool m_freeform = false;
};
