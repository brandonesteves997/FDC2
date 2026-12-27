// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// A small self-signed X.509 certificate (DER) for FDC2's adb key: Wireless debugging identifies FDC2 by it.
// Written by hand (a few lines of DER) so FDC2 needs no certificate library.

import java.io.ByteArrayOutputStream;
import java.math.BigInteger;
import java.security.KeyPair;
import java.security.Signature;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;
import java.util.TimeZone;

public final class SelfSigned {
    private SelfSigned() {}

    // sha256WithRSAEncryption (1.2.840.113549.1.1.11) with NULL parameters
    private static final byte[] SHA256_RSA = { 0x30, 0x0d, 0x06, 0x09, 0x2a, (byte) 0x86, 0x48, (byte) 0x86, (byte) 0xf7, 0x0d, 0x01, 0x01, 0x0b, 0x05, 0x00 };

    public static byte[] make(KeyPair kp, String name) throws Exception {
        byte[] dn = seq(set(seq(cat(new byte[] { 0x06, 0x03, 0x55, 0x04, 0x03 }, tlv(0x0c, name.getBytes("UTF-8"))))));   // CN=name
        long now = System.currentTimeMillis();
        byte[] validity = seq(cat(time(new Date(now - 86400000L)), time(new Date(now + 20L * 365 * 86400000L))));
        byte[] tbs = seq(cat(
                tlv(0xa0, tlv(0x02, new byte[] { 0x02 })),                        // version 3
                tlv(0x02, BigInteger.valueOf(now).toByteArray()),                 // serial number
                SHA256_RSA, dn, validity, dn,
                kp.getPublic().getEncoded()));                                    // already a SubjectPublicKeyInfo
        Signature s = Signature.getInstance("SHA256withRSA");
        s.initSign(kp.getPrivate());
        s.update(tbs);
        byte[] sig = s.sign();
        byte[] bits = new byte[sig.length + 1];                                  // BIT STRING: 0 unused bits
        System.arraycopy(sig, 0, bits, 1, sig.length);
        return seq(cat(tbs, SHA256_RSA, tlv(0x03, bits)));
    }

    private static byte[] time(Date d) throws Exception {                        // UTCTime (fine until 2049)
        SimpleDateFormat f = new SimpleDateFormat("yyMMddHHmmss'Z'", Locale.US);
        f.setTimeZone(TimeZone.getTimeZone("UTC"));
        return tlv(0x17, f.format(d).getBytes("US-ASCII"));
    }

    private static byte[] seq(byte[] b) { return tlv(0x30, b); }
    private static byte[] set(byte[] b) { return tlv(0x31, b); }

    private static byte[] tlv(int tag, byte[] v) {
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        o.write(tag);
        int n = v.length;
        if (n < 128) o.write(n);
        else if (n < 256) { o.write(0x81); o.write(n); }
        else if (n < 65536) { o.write(0x82); o.write(n >> 8); o.write(n & 0xff); }
        else { o.write(0x83); o.write(n >> 16); o.write((n >> 8) & 0xff); o.write(n & 0xff); }
        o.write(v, 0, n);
        return o.toByteArray();
    }

    private static byte[] cat(byte[]... parts) {
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        for (byte[] p : parts) o.write(p, 0, p.length);
        return o.toByteArray();
    }
}
