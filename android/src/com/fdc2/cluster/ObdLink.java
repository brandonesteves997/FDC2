package com.fdc2.cluster;

import android.Manifest;
import android.app.Activity;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothSocket;
import android.content.Context;
import android.content.pm.PackageManager;
import android.os.Build;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.UUID;

// The Bluetooth link to an ELM327 OBD-II adapter (classic Bluetooth, the serial port profile). FDC2's C++ side
// (e85ui/obdreader.cpp) does all the talking; this only keeps the socket: open() connects in the background,
// state() says how it went, write() sends, read() hands over what has arrived since the last call.
public class ObdLink {
    private static final UUID SPP = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB");
    private static volatile int state = 0;          // 0 closed, 1 connecting, 2 open, 3 failed
    private static volatile String error = "";
    private static BluetoothSocket socket;
    private static OutputStream out;
    private static final ByteArrayOutputStream got = new ByteArrayOutputStream();
    private static Thread reader;

    // Android 12+ asks for "Nearby devices" before an app may use Bluetooth
    static boolean allowed(Context ctx) {
        if (Build.VERSION.SDK_INT < 31) return true;
        if (ctx.checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED) return true;
        if (ctx instanceof Activity)
            ((Activity) ctx).requestPermissions(new String[] { Manifest.permission.BLUETOOTH_CONNECT, Manifest.permission.BLUETOOTH_SCAN }, 7301);
        return false;
    }

    // the paired devices, as [{ name, address }] (an adapter must be paired in Android's Bluetooth settings first)
    public static String paired(Context ctx) {
        JSONArray list = new JSONArray();
        try {
            if (!allowed(ctx)) return "[]";
            BluetoothAdapter bt = BluetoothAdapter.getDefaultAdapter();
            if (bt == null) return "[]";
            for (BluetoothDevice d : bt.getBondedDevices()) {
                JSONObject o = new JSONObject();
                o.put("name", d.getName() == null ? d.getAddress() : d.getName());
                o.put("address", d.getAddress());
                list.put(o);
            }
        } catch (Throwable t) {
            error = t.toString();
        }
        return list.toString();
    }

    public static synchronized void open(final Context ctx, final String address) {
        close();
        state = 1;
        error = "";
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

    public static int state() { return state; }
    public static String error() { return error; }

    public static void write(byte[] b) {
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
        state = 0;
    }
}
