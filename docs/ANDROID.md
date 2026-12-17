# FDC2 for Android

The same cluster, themes and gauges as the head unit, running as an Android app. Step 1: the app opens, shows the
active theme and its moving parts, and keeps its themes in its own folder. Step 2: FDC2 can be the home screen and the
CarPlay widget's box becomes a window for other apps. Car data (OBD2 / CAN) comes after that.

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

## Step 2: apps in the CarPlay box
The theme needs a CarPlay widget; on Android that widget's box is where other apps appear.
- **First time:** the box lists your apps. Tap one (Maps, Spotify ...) and it opens in a floating window over the box.
- **Tap the box** to bring the app back. **Press and hold** it to pick a different app.
- The app you last used comes back by itself when FDC2 starts.
- **Home screen:** press Home and Android asks which home app to use. Pick FDC2 and "Always". To undo it: Android
  Settings > Apps > Default apps > Home app.
- **Screen size (black bars):** Menu > **Screen size**. Pick the screen the cluster is drawn for; on a screen of another
  shape it keeps that shape and the rest is black. **Fill the screen** stretches it instead.
- **Exit to head unit:** Menu > **Exit to head unit** opens the head unit's own home screen. Home brings FDC2 back.
- **Car data:** Menu > Settings > **Car data**: CAN bus or OBD-II. (The setting is stored now; reading the data comes in
  the next step.)
- Settings are kept in `android.json` in the app's folder.

Floating windows need a device that allows them (most Android head units do; phones and BlueStacks usually don't). Where
they are not allowed, the app opens full screen and Home brings you back to FDC2. The box says which one you have.
The window is a rectangle: for a turned or curved CarPlay widget it is the biggest rectangle that fits inside it.

## What is not there yet
Car data (the sources are switched off on Android until they are built).
