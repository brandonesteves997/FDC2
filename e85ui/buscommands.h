#pragma once
#include <QObject>
#include <QVariant>

class IbusSource;

// Lets QML buttons send I-Bus commands (exposed to QML as "Commands").
// SIMULATOR telegram formats (see e85_sim.py): not verified real E85 traffic.
//   window: [0x7C][side 1=driver 2=passenger][dir 1=up 2=down]   -> GM5
//   roof:   [0x7D][1=open 0=close]                               -> GM5
class BusCommands : public QObject
{
    Q_OBJECT
public:
    explicit BusCommands(IbusSource *ibus, QObject *parent = nullptr);

    Q_INVOKABLE void window(int side, int dir);
    Q_INVOKABLE void roof(bool open);
    Q_INVOKABLE void climate(const QString &key, const QVariant &value);   // SIMULATED: logged only, real IHKA telegrams are not mapped yet

private:
    IbusSource *m_ibus;
};
