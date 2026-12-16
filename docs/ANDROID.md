# FDC2 for Android

The same cluster, themes and gauges as the head unit, running as an Android app. Step 1 (this): the app opens, shows the
active theme and its moving parts, and keeps its themes in its own folder. Step 2: the CarPlay widget's box becomes a
window for other apps (launcher mode). Car data (OBD2 / CAN) comes after that.

## Getting the APK (no Android tools needed)
1. Push the repo to GitHub.
2. GitHub > Actions > **Android APK** > **Run workflow**.
3. When it finishes, download the artifact: `fdc2-x86_64` for BlueStacks and emulators, `fdc2-arm64_v8a` for phones and
   most head units.

## Installing
- **BlueStacks:** drag the `.apk` onto its window (or Install APK in its side bar). Use the x86_64 one.
- **Phone / head unit:** `adb install fdc2-arm64_v8a.apk`, or copy the file across and open it.

## Where it keeps things
The app's own folder (no permissions needed): `Android/data/com.fdc2.cluster/files/` on shared storage for some devices, or
its private folder on others. The themes that come with the repo are copied into `themes/` the first time it runs.

## What is not there yet
Car data (the sources are switched off on Android until they are built), the CarPlay-window launcher, freeform check.
