# Getting started

How to get FDC2 Studio (and FDC2 OS, the head unit) running on a Windows PC through Ubuntu, from nothing.
Until there is a proper app to click, FDC2 runs from the Ubuntu terminal. Every step is a command to copy and paste.

## 1. Ubuntu on Windows (once)

Open **PowerShell as administrator** and run:

```
wsl --install -d Ubuntu-24.04
```

Restart the PC when asked, then open **Ubuntu** from the Start menu and choose a user name and password.

## 2. The tools FDC2 needs (once)

In Ubuntu:

```
sudo apt update && sudo apt install -y git build-essential cmake ninja-build python3-numpy socat can-utils qt6-base-dev qt6-declarative-dev qt6-quick3d-dev qt6-shadertools-dev qt6-svg-dev 'qml6-module-*'
```

## 3. Get FDC2 (once)

```
cd ~ && git clone https://github.com/brandonesteves997/FDC2.git && cd FDC2 && ./build.sh
```

The first build takes a few minutes and ends with `--- built OK ---`.

## 4. Start it (every time)

```
cd ~/FDC2 && ./run.sh
```

| Command | What starts |
| --- | --- |
| `./run.sh` | FDC2 Studio, drawn by the processor (the usual way, works everywhere) |
| `./run.sh studio gpu` | FDC2 Studio on the graphics card (faster; on WSL the colours can look yellow) |
| `./run.sh os` | FDC2 OS, the head unit, as it runs in the car |

Close the window, or press **Ctrl+C** in the terminal, to stop.

## 5. Your themes and parts

FDC2 Studio keeps everything in **Downloads\FDC2** on Windows (it makes the folder the first time it starts).
Open it in File Explorer: `README.txt` says what each folder is, and `BUILD_SPEC.txt` is a step-by-step guide to
building your own themes and parts.

## 6. Getting the latest version

```
cd ~/FDC2 && git pull && ./build.sh
```

## 7. A pretend car (optional)

To drive FDC2 OS from a simulated car instead of a real one, in a second Ubuntu window:

```
cd ~/FDC2 && scripts/sim-up.sh && python3 sim/fdc2_sim.py
```

FDC2 Studio has its own simulator built in (Test Drive), so it does not need this.

## When something goes wrong

- **`command not found` or a missing package while building:** run step 2 again.
- **The build fails after moving or renaming the folder:** `./build.sh clean` builds it fresh.
- **The window is blank or flickers:** use `./run.sh` (processor drawing) rather than `gpu`.
- **Colours look yellow:** that is the graphics card through WSL; `./run.sh` without `gpu` fixes it.
