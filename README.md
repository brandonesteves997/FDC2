# FDC2

FDC2 stands for **FreeForm Digital Car Cluster**: car dashboards you design yourself, first made for a 2003 BMW Z4 (E85).

- **FDC2 app**: the Android app and launcher that shows your themes on a phone, tablet or Android head unit.
- **FDC2 Studio**: the theme editor for Windows and Ubuntu.
- **FDC2 OS**: the car's own system for a Raspberry Pi 5. On the back burner for now.

A theme is one `.fdc2theme` file. Older `.e85theme` files still open. Built with Qt 6 (QML) and Buildroot.

The full specification, build phases and progress checklist:
[FDC2 OS and FDC2 Studio spec](https://claude.ai/artifact/N1JYv1p4q13fySg3PoQytj)

## Licence

FDC2 is open source under the [GNU GPL 3](LICENSE), with the extra terms in [licences/FDC2.txt](licences/FDC2.txt): keep the credit, say when
you changed it, and do not use the FDC2 name or logo for something else. Themes you make with the Studio are yours. What FDC2 is built with is
listed in [licences](licences).

## Folders

| Folder | What it holds |
| --- | --- |
| `fdc2ui/` | Shared library: car data (CAN, I-Bus), themes, layouts, gauges, widgets, art (QML module `FDC2`) |
| `headunit/` | The in-car app (theme editing switched off) |
| `studio/` | The FDC2 Studio app |
| `sim/` | `fdc2_sim.py`, the simulated car (CAN and I-Bus) |
| `scripts/` | Simulator start-up (`sim-up.sh`), Buildroot and QEMU helpers |
| `br2-external-fdc2os/` | Buildroot external tree for the car image |
| `themes/` | How a colour set or theme is written (none are kept here) |
| `assets/telltales/` | The project's own warning-lamp set (ISO 2575 shapes) |
| `assets/theme-examples/` | `THEME_SPEC.txt` and example graphics |
| `tools/blender/` | Blender scripts for the Z4 wireframe model |
| `docs/` | Project brief, hand-over notes |

## Getting started (Ubuntu / WSL2)

New here? **[docs/GETTING_STARTED.md](docs/GETTING_STARTED.md)** goes from a fresh Windows PC to FDC2 Studio running,
one command at a time. In short:

```
git clone https://github.com/brandonesteves997/FDC2.git && cd FDC2 && ./build.sh
./run.sh            # FDC2 Studio
./run.sh os         # FDC2 OS, the head unit
```

`./build.sh` builds (`./build.sh clean` from scratch). To drive FDC2 OS from a simulated car, run
`scripts/sim-up.sh` and `python3 sim/fdc2_sim.py` first. Making your own themes and parts: `BUILD_SPEC.txt` in
your FDC2 Studio folder (Documents\FDC2 Studio on Windows; from `studio/readmes/build_spec.txt`).
