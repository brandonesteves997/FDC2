# E85 head unit and Theme Studio

A custom infotainment system for a 2003 BMW Z4 (E85): an in-car **head unit** app and a
**Theme Studio** desktop app for designing its themes. Built with Qt 6 (QML) and Buildroot.

The full specification, build phases and progress checklist:
[E85 Head Unit and Theme Studio spec](https://claude.ai/artifact/N1JYv1p4q13fySg3PoQytj)

## Folders

| Folder | What it holds |
| --- | --- |
| `e85ui/` | Shared library: car data (CAN, I-Bus), themes, layouts, gauges, widgets, art (QML module `E85`) |
| `headunit/` | The in-car app (theme editing switched off) |
| `studio/` | The Theme Studio app |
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

Run the head unit with `./build/headunit/e85-headunit` and the Theme Studio with
`./build/studio/e85-studio`. Start the simulated car first with `scripts/sim-up.sh` and `python3 sim/e85_sim.py`.
