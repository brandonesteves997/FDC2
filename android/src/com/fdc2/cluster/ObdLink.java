// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

import android.Manifest;
import android.app.Activity;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothGatt;
import android.bluetooth.BluetoothGattCallback;
import android.bluetooth.BluetoothGattCharacteristic;
import android.bluetooth.BluetoothGattDescriptor;
import android.bluetooth.BluetoothGattService;
import android.bluetooth.BluetoothProfile;
import android.bluetooth.BluetoothSocket;
import android.bluetooth.le.BluetoothLeScanner;
import android.bluetooth.le.ScanCallback;
import android.bluetooth.le.ScanResult;
import android.bluetooth.le.ScanSettings;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageManager;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

// The Bluetooth link to an ELM327 OBD-II adapter. FDC2's C++ side (fdc2ui/obdreader.cpp) does all the talking; this
// only keeps the link: open() connects in the background, state() says how it went, write() sends, read() hands over
// what has arrived since the last call. Two kinds of adapter:
//   classic Bluetooth (the serial port profile): most cheap ELM327s, Vgate iCar Pro, OBDLink LX/MX. Paired in
//     Android's Bluetooth settings (PIN usually 1234 or 0000); the address is the plain MAC.
//   Bluetooth LE: Carista EVO, Veepeak BLE, vLinker, OBDLink CX, Vgate iCar Pro BLE. Never paired in Android: FDC2
//     finds them itself (scan()) and keeps them as "ble:" + the MAC. They have one service with a "notify" part (the
//     adapter's answers) and a "write" part (FDC2's commands); FDC2 knows the usual ones and otherwise takes the first
//     service that has both.
// The OBD setup wizard (ObdSetup.qml) uses scan(), found(), btState() and requestAccess().
public class ObdLink {
    private static final String TAG = "FDC2-OBD";
    private static final UUID SPP = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB");
    private static final UUID CCCD = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb");
    // the usual Bluetooth LE ELM327 services: { service, notify part, write part }
    private static final String[][] KNOWN_BLE = {
        { "0000fff0", "0000fff1", "0000fff2" },     // most clones, Veepeak, vLinker
        { "0000ffe0", "0000ffe1", "0000ffe1" },     // HM-10 style: one part does both
        { "000018f0", "00002af0", "00002af1" },     // Kiwi 3 and similar
        { "e7810a71", "bef8d6c9", "bef8d6c9" },     // Vgate iCar Pro BLE
    };
    // names that look like an OBD adapter (shown first in the wizard)
    private static final String[] OBD_NAMES = { "obd", "elm", "carista", "vgate", "icar", "vlink", "v-link", "obdlink",
        "veepeak", "kiwi", "konnwei", "lelink", "viecar", "scan", "kw9", "bafx", "tonwon", "lonauto", "torque" };

    private static volatile int state = 0;          // 0 closed, 1 connecting, 2 open, 3 failed
    private static volatile String error = "";
    private static BluetoothSocket socket;
    private static OutputStream out;
    private static final ByteArrayOutputStream got = new ByteArrayOutputStream();
    private static Thread reader;
    private static final Handler main = new Handler(Looper.getMainLooper());

    // ---------------------------------------------------------------- permission and state
    // Android 12+ asks for "Nearby devices" before an app may use Bluetooth; Android 11 and older need location for a
    // search (FDC2 never uses the location itself)
    static String[] needed() {
        if (Build.VERSION.SDK_INT >= 31) return new String[] { Manifest.permission.BLUETOOTH_CONNECT, Manifest.permission.BLUETOOTH_SCAN };
        if (Build.VERSION.SDK_INT >= 23) return new String[] { Manifest.permission.ACCESS_FINE_LOCATION };
        return new String[0];
    }
    static boolean granted(Context ctx) {
        if (Build.VERSION.SDK_INT < 23) return true;
        for (String p : needed())
            if (ctx.checkSelfPermission(p) != PackageManager.PERMISSION_GRANTED) return false;
        return true;
    }
    static boolean allowed(Context ctx) {
        if (granted(ctx)) return true;
        requestAccess(ctx);
        return false;
    }
    // asks for "Nearby devices" (or location on Android 11 and older): Android's own question
    public static void requestAccess(Context ctx) {
        try {
            Activity a = ctx instanceof Activity ? (Activity) ctx : AppWindow.activity(ctx);
            if (a != null && Build.VERSION.SDK_INT >= 23) a.requestPermissions(needed(), 7301);
        } catch (Throwable t) {
            Log.w(TAG, "permission: " + t);
        }
    }

    // for the wizard: "none" (no Bluetooth), "noaccess" (Nearby devices not allowed), "off" or "on"
    public static String btState(Context ctx) {
        try {
            BluetoothAdapter bt = BluetoothAdapter.getDefaultAdapter();
            if (bt == null) return "none";
            if (!granted(ctx)) return "noaccess";
            return bt.isEnabled() ? "on" : "off";
        } catch (Throwable t) {
            return "noaccess";
        }
    }

    // asks Android to switch Bluetooth on (its own question)
    public static void askBluetoothOn(Context ctx) {
        try {
            Intent i = new Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE);
            Activity a = AppWindow.activity(ctx);
            if (a != null) a.startActivity(i);
            else { i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK); ctx.startActivity(i); }
        } catch (Throwable t) {
            Log.w(TAG, "Bluetooth on: " + t);
        }
    }

    static boolean looksObd(String name) {
        if (name == null) return false;
        String n = name.toLowerCase(Locale.ROOT);
        for (String k : OBD_NAMES) if (n.contains(k)) return true;
        return false;
    }

    // the paired devices, as [{ name, address }] (Menu > Bluetooth adapter; Bluetooth LE ones get "ble:")
    public static String paired(Context ctx) {
        JSONArray list = new JSONArray();
        try {
            if (!allowed(ctx)) return "[]";
            BluetoothAdapter bt = BluetoothAdapter.getDefaultAdapter();
            if (bt == null) return "[]";
            for (BluetoothDevice d : bt.getBondedDevices()) {
                JSONObject o = new JSONObject();
                o.put("name", d.getName() == null ? d.getAddress() : d.getName());
                o.put("address", (d.getType() == BluetoothDevice.DEVICE_TYPE_LE ? "ble:" : "") + d.getAddress());
                list.put(o);
            }
            synchronized (found) {             // and the Bluetooth LE adapters the last search found
                for (Map.Entry<String, JSONObject> e : found.entrySet())
                    if (e.getKey().startsWith("ble:")) {
                        JSONObject o = new JSONObject();
                        o.put("name", e.getValue().optString("name") + " (Bluetooth LE)");
                        o.put("address", e.getKey());
                        list.put(o);
                    }
            }
        } catch (Throwable t) {
            error = t.toString();
        }
        return list.toString();
    }

    // ---------------------------------------------------------------- the search (the wizard)
    private static final Map<String, JSONObject> found = new LinkedHashMap<>();
    private static volatile boolean scanning;
    private static ScanCallback leCb;
    private static BroadcastReceiver classicRx;
    private static long scanEnds;

    // searches for 15 s: paired adapters at once, then Bluetooth LE adapters and classic ones that aren't paired yet
    public static String scan(Context ctx) {
        final Context app = ctx.getApplicationContext();
        if (!allowed(ctx)) return "Allow Nearby devices first";
        final BluetoothAdapter bt = BluetoothAdapter.getDefaultAdapter();
        if (bt == null) return "This device has no Bluetooth";
        if (!bt.isEnabled()) return "Bluetooth is off";
        stopScan(app);
        synchronized (found) { found.clear(); }
        try {
            for (BluetoothDevice d : bt.getBondedDevices())
                add(d.getType() == BluetoothDevice.DEVICE_TYPE_LE ? "ble" : "classic", d, true, 0);
        } catch (Throwable t) { Log.w(TAG, "paired list: " + t); }
        scanning = true;
        scanEnds = System.currentTimeMillis() + 15000;
        try {                                   // Bluetooth LE
            BluetoothLeScanner le = bt.getBluetoothLeScanner();
            if (le != null) {
                leCb = new ScanCallback() {
                    @Override public void onScanResult(int type, ScanResult r) { seen(r); }
                    @Override public void onBatchScanResults(List<ScanResult> rs) { for (ScanResult r : rs) seen(r); }
                    @Override public void onScanFailed(int code) { Log.w(TAG, "Bluetooth LE search failed: " + code); }
                    private void seen(ScanResult r) {
                        BluetoothDevice d = r.getDevice();
                        String name = d.getName();
                        if (name == null && r.getScanRecord() != null) name = r.getScanRecord().getDeviceName();
                        if (name == null || name.trim().isEmpty()) return;       // nameless: phones, watches, beacons
                        addNamed("ble", d, name, false, r.getRssi());
                    }
                };
                ScanSettings s = new ScanSettings.Builder().setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build();
                le.startScan(null, s, leCb);
            }
        } catch (Throwable t) { Log.w(TAG, "Bluetooth LE search: " + t); }
        try {                                   // classic, not paired yet (pairing happens when FDC2 first connects)
            classicRx = new BroadcastReceiver() {
                @Override public void onReceive(Context c, Intent i) {
                    BluetoothDevice d = i.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE);
                    if (d == null || d.getType() == BluetoothDevice.DEVICE_TYPE_LE) return;
                    short rssi = i.getShortExtra(BluetoothDevice.EXTRA_RSSI, (short) 0);
                    if (d.getName() != null) add("classic", d, d.getBondState() == BluetoothDevice.BOND_BONDED, rssi);
                }
            };
            if (Build.VERSION.SDK_INT >= 26) app.registerReceiver(classicRx, new IntentFilter(BluetoothDevice.ACTION_FOUND), Context.RECEIVER_EXPORTED);
            else app.registerReceiver(classicRx, new IntentFilter(BluetoothDevice.ACTION_FOUND));
            bt.startDiscovery();
        } catch (Throwable t) { Log.w(TAG, "classic search: " + t); }
        main.postDelayed(() -> stopScan(app), 15000);
        return "";
    }

    public static boolean scanning() { return scanning; }
    public static int scanLeft() { return scanning ? (int) Math.max(0, (scanEnds - System.currentTimeMillis()) / 1000) : 0; }

    public static void stopScan(Context ctx) {
        scanning = false;
        try {
            BluetoothAdapter bt = BluetoothAdapter.getDefaultAdapter();
            if (bt != null) {
                if (leCb != null && bt.getBluetoothLeScanner() != null) bt.getBluetoothLeScanner().stopScan(leCb);
                bt.cancelDiscovery();
            }
        } catch (Throwable ignored) { }
        leCb = null;
        try { if (classicRx != null) ctx.getApplicationContext().unregisterReceiver(classicRx); } catch (Throwable ignored) { }
        classicRx = null;
    }

    private static void add(String kind, BluetoothDevice d, boolean paired, int rssi) {
        addNamed(kind, d, d.getName() == null ? d.getAddress() : d.getName(), paired, rssi);
    }
    private static void addNamed(String kind, BluetoothDevice d, String name, boolean paired, int rssi) {
        try {
            String key = (kind.equals("ble") ? "ble:" : "") + d.getAddress();
            JSONObject o = new JSONObject();
            o.put("name", name);
            o.put("address", key);
            o.put("kind", kind);
            o.put("paired", paired);
            o.put("obd", looksObd(name));
            o.put("rssi", rssi);
            synchronized (found) {
                JSONObject old = found.get(key);
                if (old != null && old.optBoolean("paired")) o.put("paired", true);
                found.put(key, o);
            }
        } catch (Throwable ignored) { }
    }

    // what the search found: OBD-looking ones first, then the nearest
    public static String found() {
        List<JSONObject> l;
        synchronized (found) { l = new ArrayList<>(found.values()); }
        l.sort((a, b) -> {
            int o = Boolean.compare(b.optBoolean("obd"), a.optBoolean("obd"));
            if (o != 0) return o;
            int ra = a.optInt("rssi"), rb = b.optInt("rssi");
            return Integer.compare(rb == 0 ? -200 : rb, ra == 0 ? -200 : ra);
        });
        JSONArray out = new JSONArray();
        for (JSONObject o : l) out.put(o);
        return out.toString();
    }

    // ---------------------------------------------------------------- the link
    public static synchronized void open(final Context ctx, final String address) {
        close();
        state = 1;
        error = "";
        if (address != null && address.startsWith("ble:")) {
            openBle(ctx.getApplicationContext(), address.substring(4));
            return;
        }
        new Thread(() -> {
            try {
                if (!allowed(ctx)) throw new Exception("allow Nearby devices for FDC2, then it tries again");
                BluetoothAdapter bt = BluetoothAdapter.getDefaultAdapter();
                if (bt == null) throw new Exception("this device has no Bluetooth");
                if (!bt.isEnabled()) throw new Exception("Bluetooth is off");
                BluetoothDevice dev = bt.getRemoteDevice(address);
                try { bt.cancelDiscovery(); } catch (Throwable ignored) { }
                BluetoothSocket s;
                try {
                    s = dev.createRfcommSocketToServiceRecord(SPP);
                    s.connect();
                } catch (Exception first) {
                    // many cheap adapters only answer on channel 1, without the service lookup
                    s = (BluetoothSocket) dev.getClass().getMethod("createRfcommSocket", int.class).invoke(dev, 1);
                    s.connect();
                }
                synchronized (ObdLink.class) {
                    socket = s;
                    out = s.getOutputStream();
                    got.reset();
                }
                final InputStream in = s.getInputStream();
                reader = new Thread(() -> {
                    byte[] buf = new byte[512];
                    try {
                        while (true) {
                            int n = in.read(buf);
                            if (n < 0) break;
                            synchronized (got) { got.write(buf, 0, n); }
                        }
                    } catch (Exception e) {
                        error = "the adapter disconnected";
                    }
                    state = 0;
                });
                reader.start();
                state = 2;
            } catch (Throwable t) {
                error = t.getMessage() != null ? t.getMessage() : t.toString();
                state = 3;
            }
        }, "fdc2-obd").start();
    }

    // ---- Bluetooth LE ----
    private static BluetoothGatt gatt;
    private static BluetoothGattCharacteristic txChar, rxChar;
    private static final ArrayDeque<byte[]> txQueue = new ArrayDeque<>();
    private static boolean txBusy;
    private static int chunk = 20;                   // bytes per write (more once the adapter agrees a bigger MTU)

    private static int gen;                          // each open() counts up, so an old time-out can't end a new try
    private static void openBle(final Context app, final String mac) {
        final int myGen = ++gen;
        main.post(() -> {
            try {
                if (!granted(app)) throw new Exception("allow Nearby devices for FDC2, then it tries again");
                BluetoothAdapter bt = BluetoothAdapter.getDefaultAdapter();
                if (bt == null) throw new Exception("this device has no Bluetooth");
                if (!bt.isEnabled()) throw new Exception("Bluetooth is off");
                stopScan(app);
                BluetoothDevice dev = bt.getRemoteDevice(mac);
                synchronized (ObdLink.class) {
                    got.reset();
                    txQueue.clear();
                    txBusy = false;
                    chunk = 20;
                    gatt = Build.VERSION.SDK_INT >= 23 ? dev.connectGatt(app, false, gattCb, BluetoothDevice.TRANSPORT_LE)
                                                       : dev.connectGatt(app, false, gattCb);
                }
                // no answer in 15 s: the adapter is asleep, out of range or held by another app
                main.postDelayed(() -> { if (state == 1 && myGen == gen) fail("no answer from the adapter: is the ignition on, and is "
                                                               + "the adapter's own app (Carista) closed?"); }, 15000);
            } catch (Throwable t) {
                fail(t.getMessage() != null ? t.getMessage() : t.toString());
            }
        });
    }

    private static void fail(String why) {
        error = why;
        state = 3;
        Log.w(TAG, "Bluetooth LE: " + why);
        synchronized (ObdLink.class) {
            try { if (gatt != null) { gatt.disconnect(); gatt.close(); } } catch (Throwable ignored) { }
            gatt = null;
        }
    }

    private static String shortId(UUID u) { return u.toString().substring(0, 8).toLowerCase(Locale.ROOT); }

    // picks the adapter's serial service: a known one, or else the first non-standard service with notify and write
    private static boolean pickParts(BluetoothGatt g) {
        rxChar = txChar = null;
        List<BluetoothGattService> ss = g.getServices();
        for (String[] k : KNOWN_BLE)
            for (BluetoothGattService s : ss) {
                if (!shortId(s.getUuid()).equals(k[0])) continue;
                BluetoothGattCharacteristic n = null, w = null;
                for (BluetoothGattCharacteristic c : s.getCharacteristics()) {
                    if (shortId(c.getUuid()).equals(k[1]) && canNotify(c)) n = c;
                    if (shortId(c.getUuid()).equals(k[2]) && canWrite(c)) w = c;
                }
                if (n != null && w != null) { rxChar = n; txChar = w; return true; }
            }
        for (BluetoothGattService s : ss) {
            String id = shortId(s.getUuid());
            if (id.startsWith("00001800") || id.startsWith("00001801") || id.startsWith("0000180a")
                || id.startsWith("0000180f") || id.startsWith("0000fe59")) continue;     // generic, device info, battery, firmware update
            BluetoothGattCharacteristic n = null, w = null;
            for (BluetoothGattCharacteristic c : s.getCharacteristics()) {
                if (n == null && canNotify(c)) n = c;
                if (w == null && canWrite(c)) w = c;
            }
            if (n != null && w != null) { rxChar = n; txChar = w; return true; }
        }
        return false;
    }
    private static boolean canNotify(BluetoothGattCharacteristic c) {
        return (c.getProperties() & (BluetoothGattCharacteristic.PROPERTY_NOTIFY | BluetoothGattCharacteristic.PROPERTY_INDICATE)) != 0;
    }
    private static boolean canWrite(BluetoothGattCharacteristic c) {
        return (c.getProperties() & (BluetoothGattCharacteristic.PROPERTY_WRITE | BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE)) != 0;
    }

    private static void arrived(byte[] v) {
        if (v == null || v.length == 0) return;
        synchronized (got) { got.write(v, 0, v.length); }
    }

    @SuppressWarnings("deprecation")
    private static final BluetoothGattCallback gattCb = new BluetoothGattCallback() {
        @Override public void onConnectionStateChange(BluetoothGatt g, int status, int newState) {
            if (newState == BluetoothProfile.STATE_CONNECTED) {
                Log.i(TAG, "Bluetooth LE connected, asking for a bigger packet size");
                if (Build.VERSION.SDK_INT < 21 || !g.requestMtu(185)) g.discoverServices();
            } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                if (state == 2) { error = "the adapter disconnected"; state = 0; }
                else if (state == 1) fail("could not connect (Bluetooth error " + status + ")");
                synchronized (ObdLink.class) { try { g.close(); } catch (Throwable ignored) { } if (gatt == g) gatt = null; }
            }
        }
        @Override public void onMtuChanged(BluetoothGatt g, int mtu, int status) {
            if (status == BluetoothGatt.GATT_SUCCESS && mtu > 23) chunk = Math.min(mtu - 3, 180);
            g.discoverServices();
        }
        @Override public void onServicesDiscovered(BluetoothGatt g, int status) {
            if (status != BluetoothGatt.GATT_SUCCESS || !pickParts(g)) {
                fail("this Bluetooth LE device doesn't look like an OBD adapter");
                return;
            }
            Log.i(TAG, "Bluetooth LE adapter: notify " + rxChar.getUuid() + ", write " + txChar.getUuid());
            g.setCharacteristicNotification(rxChar, true);
            BluetoothGattDescriptor d = rxChar.getDescriptor(CCCD);
            if (d == null) { state = 2; return; }           // notifies without being asked
            byte[] on = (rxChar.getProperties() & BluetoothGattCharacteristic.PROPERTY_NOTIFY) != 0
                        ? BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE : BluetoothGattDescriptor.ENABLE_INDICATION_VALUE;
            if (Build.VERSION.SDK_INT >= 33) g.writeDescriptor(d, on);
            else { d.setValue(on); g.writeDescriptor(d); }
        }
        @Override public void onDescriptorWrite(BluetoothGatt g, BluetoothGattDescriptor d, int status) {
            if (status == BluetoothGatt.GATT_SUCCESS) state = 2;
            else fail("the adapter refused to send its answers (Bluetooth error " + status + ")");
        }
        // Android 12 and older
        @Override public void onCharacteristicChanged(BluetoothGatt g, BluetoothGattCharacteristic c) { arrived(c.getValue()); }
        // Android 13+ (calls only this one when it is there)
        public void onCharacteristicChanged(BluetoothGatt g, BluetoothGattCharacteristic c, byte[] v) { arrived(v); }
        @Override public void onCharacteristicWrite(BluetoothGatt g, BluetoothGattCharacteristic c, int status) {
            synchronized (ObdLink.class) { txBusy = false; }
            pump();
        }
    };

    // Bluetooth LE sends one write at a time, each at most `chunk` bytes
    @SuppressWarnings("deprecation")
    private static void pump() {
        main.post(() -> {
            byte[] b;
            BluetoothGatt g;
            BluetoothGattCharacteristic c;
            synchronized (ObdLink.class) {
                if (txBusy || txQueue.isEmpty() || gatt == null || txChar == null) return;
                b = txQueue.poll();
                g = gatt;
                c = txChar;
                txBusy = true;
            }
            int type = (c.getProperties() & BluetoothGattCharacteristic.PROPERTY_WRITE) != 0
                       ? BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT : BluetoothGattCharacteristic.WRITE_TYPE_NO_RESPONSE;
            boolean ok;
            if (Build.VERSION.SDK_INT >= 33) ok = g.writeCharacteristic(c, b, type) == BluetoothGatt.GATT_SUCCESS;
            else { c.setWriteType(type); c.setValue(b); ok = g.writeCharacteristic(c); }
            if (!ok) {                                   // the stack is busy: try the same piece again shortly
                synchronized (ObdLink.class) { txQueue.addFirst(b); txBusy = false; }
                main.postDelayed(ObdLink::pump, 30);
            }
        });
    }

    public static int state() { return state; }
    public static String error() { return error; }

    public static void write(byte[] b) {
        synchronized (ObdLink.class) {
            if (gatt != null) {
                for (int i = 0; i < b.length; i += chunk) txQueue.add(Arrays.copyOfRange(b, i, Math.min(b.length, i + chunk)));
                pump();
                return;
            }
        }
        try {
            OutputStream o;
            synchronized (ObdLink.class) { o = out; }
            if (o != null) { o.write(b); o.flush(); }
        } catch (Exception e) {
            error = "could not send to the adapter";
            state = 0;
        }
    }

    public static byte[] read() {
        synchronized (got) {
            byte[] b = got.toByteArray();
            got.reset();
            return b;
        }
    }

    public static synchronized void close() {
        try { if (socket != null) socket.close(); } catch (Exception ignored) { }
        socket = null;
        out = null;
        final BluetoothGatt g = gatt;
        gatt = null;
        txQueue.clear();
        txBusy = false;
        if (g != null) main.post(() -> { try { g.disconnect(); g.close(); } catch (Throwable ignored) { } });
        state = 0;
    }
}
