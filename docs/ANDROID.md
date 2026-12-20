# FDC2 for Android

The same cluster, themes and gauges as the head unit, running as an Android app. Step 1: the app opens, shows the
active theme and its moving parts, and keeps its themes in its own folder. Step 2: FDC2 can be the home screen and the
CarPlay widget becomes the app window, where other apps appear. Car data (OBD2 / CAN) comes after that.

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

## Step 2: the app window
On FDC2 OS the theme's CarPlay widget shows CarPlay. In the Android app the same widget is the **app window**: the place
where other apps (Maps, Spotify ...) appear. The theme needs that widget for the app window to show.
- **Setup wizard (first time):** FDC2 shows a step-by-step setup screen over the cluster (not in the menus) to set up
  the app window: Developer options, Wi-Fi, FDC2's number pad ("Display over other apps"; **Use notification** skips
  it, then FDC2's notification is needed instead, Android 13+), then pairing with Wireless debugging. The first page
  has a switch, **Also make FDC2 the home screen** (on unless turned off): the helper does that, so there is no home
  screen step.
  Each step moves on by itself once done. **Later** closes it (tapping the app window opens it again),
  **Don't ask again** stops it opening by itself. Menu > App window > **Set up step by step** opens it too.
- **The app window lists your apps.** Tap one and it runs inside the window at exactly its size. FDC2 never uses
  floating windows: until the app window is set up, tapping it opens the setup wizard.
- **Tap the app window** to bring the app back. **Press and hold** it to pick a different app.
- The app you last used comes back by itself once the app window's helper runs.
- **Home screen:** press Home and Android asks which home app to use. Pick FDC2 and "Always". To undo it: Android
  Settings > Apps > Default apps > Home app.
- **Screen size:** taken from the device each time FDC2 starts; the cluster fills the whole screen. (There is no Screen
  size setting in the Android app.)
- **Bluetooth:** Menu > Settings > **Bluetooth** opens Android's Bluetooth settings in the app window (full screen until
  the app window is set up), to pair the OBD adapter or a phone.
- **Exit to head unit:** Menu > **Exit to head unit** opens the head unit's own home screen. Home brings FDC2 back.
- **OBD setup wizard:** Menu > Settings > Car data > **Connect an adapter step by step** (it also opens by itself
  when OBD-II is picked with no adapter yet). One step at a time over the cluster: plug the adapter in with the
  ignition on and its own app closed (Carista EVO: force stop the Carista app), Bluetooth on and Nearby devices
  allowed, then a 15-second search that lists classic and **Bluetooth LE** adapters (Carista EVO, Veepeak BLE,
  vLinker, OBDLink CX, Vgate BLE ...), the ones that look like OBD adapters first. Tap yours: FDC2 shows it reaching
  the adapter, setting it up and talking to the car, then the protocol, readings a second and the engine speed.
  Bluetooth LE adapters are never paired in Android's Bluetooth settings; FDC2 keeps them as `ble:` + the address.
  A classic adapter that isn't paired yet makes Android ask for its PIN (usually 1234 or 0000) when FDC2 connects.
- **Car data:** Menu > Settings > **Car data**: CAN bus or OBD-II. With OBD-II picked, more rows appear:
  **OBD adapter** (ELM327 Bluetooth, ELM327 Wi-Fi, or USB, which is not read yet), then for Bluetooth the
  **Bluetooth adapter** (pick it from the paired devices; pair it in Bluetooth first, the code is usually 1234 or
  0000) or for Wi-Fi the adapter's **address** (most are 192.168.0.10, port 35000; join the adapter's Wi-Fi first).
  The status line says what the adapter is doing; **Read fault codes** shows the engine light's codes.
  - OBD-II gives the standard readings any car has: rpm, speed, throttle, coolant, battery, the engine light, and,
    when the car has them, oil and fuel level, intake air, airflow, engine load, timing, fuel trims, O2, fuel
    pressure, outside pressure and run time. The trip computer's average speed and consumption are worked out from
    speed and airflow (OBD has no range).
  - It also reads the European-standard (EOBD) extras when the car has them: fuel rate, lambda and its target,
    accelerator pedal, engine torque, distance with the engine light on, catalyst and exhaust temperatures, and for
    diesels DPF pressure and temperature, rail pressure, EGR and boost target.
  - It asks the car only for the readings the items on screen need (plus rpm and speed), on a built-in poll
    profile: rpm, speed, throttle, pedal and boost most often, temperatures every couple of seconds, fuel level and
    the like every 10 seconds. It times the car's answers and shares out what the car manages (older K-line cars
    about 5 to 10 readings a second, CAN cars 20 to 30, with up to six readings per request). The status line shows
    the rate.
  - Steering (the Model widget turning) comes from the phone's gyro, and the G-force widget from its accelerometer.
    The phone can sit in its holder at any angle.
  - Items a theme has that OBD cannot give (most lamps, the roof, parking sensors, window controls) stay where they
    are, greyed out with dashes. On CAN bus the OBD-only gauges and the fault codes grey out instead.
- **Choose the app:** Menu > App window > **Choose the app** lists the last 4 apps opened in the app window, **Home**
  (the list of all your apps) and **Close all**, which stops every app opened there (tap twice).
- **Orientation:** Menu > App window > **Orientation**: Landscape (the box's own shape, the standard) or Portrait,
  kept for each app.
- **Position:** Menu > App window > **Position** closes the menu and puts the sliders beside the app window, so the
  app moves live as you slide (Done, or it closes itself after 30 seconds untouched): Zoom (the app's screen bigger than the box, so its edges go out of
  view), Left / right and Up / down, kept for each app; Reset fits the box again. For example Google Maps: zoom in
  and move it left so the directions panel goes out of the box and the car sits in the middle.
- **App buttons:** a theme's App buttons tray (designed in the Studio) shows the device's apps with their own icons:
  either the last apps opened (the one showing first) or favourites. A favourite button starts with a plus: tap it
  and pick the app; hold it later to change or remove it.
- **Demo drive:** Menu > **Demo drive** plays 3 minutes on the theme: a B road, the motorway, then a twisty road.
  Only what the car data source gives moves. It goes back to the car by itself; tap again to stop early.
- **Full screen:** FDC2 fills the whole screen, behind a camera cut-out too, with Android's own bars hidden (a swipe
  in from the edge shows them for a moment).
- **Import from storage:** Menu > Themes > Library > **Import from storage** finds FDC2 theme files (`.e85theme`) on
  the device's own storage, an SD card or a USB stick, in `E85/themes`, `Download` or `Documents`. The first time,
  tap **Allow access to storage**: Android opens FDC2's "All files access" switch; turn it on and come back.
- **Browse:** under Import from storage, **Browse** lists the device's storage places (internal storage, SD card,
  USB). Open folders and tap any `.e85theme` file to import it.
- **Volume:** in the Android app the menu has **Volume** instead of Sound and Phone. Louder, Quieter, Mute, a
  Volume level list (0-100%) and Android sound settings. It sets Android's own media volume, which Maps, Spotify and
  the other apps play at.
- **Apps inside the window (FDC2's own helper, no root, no other apps):** a chosen app runs on an invisible screen
  exactly the size of the app window and FDC2 shows it there: fixed in the cluster, the right size, touches go straight
  to it. Needs Android 10 or newer. FDC2 starts a small helper of its own (`HelperServer`, running with adb's rights)
  through the device's Wireless debugging, the same way Shizuku does, so Shizuku is not needed.
  Set up once (Android 11+) with the setup wizard. Its last step: FDC2 opens Developer options; turn on Wireless
  debugging and tap **Pair device with pairing code**. FDC2's **number pad** floats at the side of the screen (the
  arrow moves it to the other side): type the 6 digits and it pairs by itself, starts the helper and comes back to
  FDC2. Without the number pad, FDC2's notification has the code box instead; it stays pinned at the top of the
  notifications until the code is in or **Cancel** is tapped.
  The first time the helper starts it also gives FDC2 its other permissions (Nearby devices for Bluetooth,
  notifications, All files access, no battery saving) and makes FDC2 the home screen (unless the wizard's switch was
  off), so none of those ask.
  **Root:** on a head unit with root, FDC2 starts the helper with it instead: no pairing and no Wi-Fi, ever.
  **No Wi-Fi after restarts, where allowed:** if adb on the device asks before letting anyone in (`ro.adb.secure=1`),
  the helper asks adb to listen on 127.0.0.1:5555 after every restart too (`persist.adb.tcp.port`). Where the head
  unit accepts that, FDC2 starts the helper after a restart with no Wi-Fi. Many head units refuse it; then Wi-Fi is
  still needed once after each restart, as before.
  After a restart FDC2 starts the helper by itself when it opens (it switches Wireless debugging on for a moment; Wi-Fi
  must be connected). **Start the helper** does it by hand. From a computer instead (any Android 10+ device):
  `adb shell sh /sdcard/Android/data/com.fdc2.cluster/files/fdc2-helper.sh`. Emulators with adb on 127.0.0.1:5555
  (BlueStacks) are found without pairing.
  Menu > App window > **Choose the app** changes the app.
- **Android buttons for themes:** in the FDC2 Studio, Parts > Controls > **Android buttons** (Back, Home, Recent,
  Head unit), as a full set, a single button or a sub menu, in the controls' styles. Back goes back in the app in the
  app window, Home shows the window's app list, Recent swaps to the app before, Head unit opens the head unit's own
  home screen. Full screen (add it in the Studio's Button setup) opens the app in the window on the whole screen;
  going back to FDC2 puts it back in the window. On FDC2 OS they do nothing.
- **Whole screen, landscape:** FDC2 hides Android's navigation buttons and status bar (swipe in from the edge to show
  them for a moment) and always stays landscape. While an app is on the whole screen (Full screen) the screen is
  locked landscape too; coming back to FDC2 puts the phone's own rotation setting back.
- **Keyboard:** an app in the window types with the on-screen keyboard on the main screen, full width along the
  bottom, over the gauges. BlueStacks hides on-screen keyboards while it uses the PC's keyboard: turn its
  on-screen keyboard on in BlueStacks' settings to see it there.
  BlueStacks: use an **Android 13 (Beta)** instance (Multi-instance Manager); the Android 9 instance is too old.
- Settings are kept in `android.json` in the app's folder.
- **Android versions:** built with Qt 6.12. It installs on Android 9 and newer (Android 13 head units, current phones
  up to Android 17) and targets Android 16, so newer phones don't show "built for an older version of Android".

The app inside the window is a rectangle: for a turned or curved app window it is the biggest rectangle that fits
inside it.

## Libraries in the Android app
Downloaded by the GitHub build (`.github/workflows/android.yml`), not kept in the repository:
libadb-android 3.1.1 (Apache-2.0, by Muntashir Al-Islam), spake2-android 2.2.1 (LGPL-3.0, unmodified),
Bouncy Castle 1.81 (MIT-style), Conscrypt 2.5.3 (Apache-2.0).

## Head units (S3r)
- **Starting:** FDC2 shows its name on a dark screen while it starts, instead of black. Menu > Settings shows how
  long the last start took, split into loading the app, set-up, the theme and the first picture.
- **Coming back:** FDC2 keeps running in the background (a small "FDC2 is running" notice) and keeps its pictures
  ready, so going back to it is quick instead of starting again.
- **The helper and Wi-Fi:** the first time the helper starts after the head unit starts up (through Wireless
  debugging, so Wi-Fi is needed then), FDC2 also switches on adb on the head unit itself (127.0.0.1:5555) until the
  next restart. If the helper then stops (some head units stop it when Wi-Fi goes off), FDC2 starts it again by
  itself through that, with no Wi-Fi. The first time, Android may ask "Allow USB debugging?": tick Always allow.
- **Apps that jump to the main screen** (CarPlay / Android Auto apps especially) are moved back into the box for a
  few seconds after they open. An app that insists on the main screen is left there.

## The music visualiser (S3v)
The visualiser widget hears the music through Android's own Visualizer (needs the Microphone permission, asked the first
time a visualiser shows). On head units where that stays silent while music plays, FDC2 asks once (each time it starts) to
capture the playback instead (Android 10+; some apps don't allow their sound to be captured). Set a visualiser to
Microphone in its widget settings to use the car's microphone. Nothing is recorded or kept: the sound only becomes the
picture, and nothing listens while no visualiser is on the screen.

## What is not there yet
USB OBD adapters (Bluetooth and Wi-Fi ELM327 adapters work). Testing on a computer: `python3 tools/fake_elm327.py`
is a pretend car; start the head unit with `E85_OBD_TCP=127.0.0.1:35000`.
