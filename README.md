# FDC2

A custom infotainment system for a 2003 BMW Z4 (E85): **FDC2 OS**, the in-car head unit, and
**FDC2 Studio**, the desktop app for designing its themes. Built with Qt 6 (QML) and Buildroot.

The full specification, build phases and progress checklist:
[FDC2 OS and FDC2 Studio spec](https://claude.ai/artifact/N1JYv1p4q13fySg3PoQytj)

## Folders

| Folder | What it holds |
| --- | --- |
| `e85ui/` | Shared library: car data (CAN, I-Bus), themes, layouts, gauges, widgets, art (QML module `E85`) |
| `headunit/` | The in-car app (theme editing switched off) |
| `studio/` | The FDC2 Studio app |
| `sim/` | `e85_sim.py`, the simulated car (CAN and I-Bus) |
| `scripts/` | Simulator start-up (`sim-up.sh`), Buildroot and QEMU helpers |
| `br2-external-e85os/` | Buildroot external tree for the car image |
| `themes/` | Theme folders |
| `assets/telltales/` | The project's own warning-lamp set (ISO 2575 shapes) |
| `assets/theme-examples/` | `THEME_SPEC.txt` and example graphics |
| `tools/blender/` | Blender scripts for the Z4 wireframe model |
| `docs/` | Project brief, hand-over notes |

## Build (Ubuntu / WSL2)

```
./build.sh
```

Run the head unit with `./build/headunit/e85-headunit` and the FDC2 Studio with
`./build/studio/e85-studio`. Start the simulated car first with `scripts/sim-up.sh` and `python3 sim/e85_sim.py`.
