# Scene items that come with the build

Copied once into the head unit's data folder and the Studio's themes and parts folder (`FDC2Core::seedSceneFolders`).

- `models/z4_e85_solid`: the solid Z4, from the Blender model (tools/blender/glb_to_car_mesh.py).
- `ground/road`, `edging/kerbs`, `prop/lamp_post`, `prop/tree`, `fx/scan_line`, `fx/speed_lines`: made by `tools/blender/make_default_scenery.py defaults`,
  which writes each one's .glb and converts it.

How to make your own: the README in each folder of the Studio's themes and parts folder (from `studio/readmes`).
- Race-track pack (also made by `tools/blender/make_default_scenery.py defaults`): `ground/race_track`; `edging/race_kerbs`,
  `edging/tyre_wall`, `edging/armco`, `edging/catch_fence`; `prop/grandstand`, `prop/floodlight`, `prop/billboard`,
  `prop/marshal_post`, `prop/tyre_stack`, `prop/start_gantry` (one only: Repeat is off, use Left and Right for a post each side).
  Each keeps its own colours (its model.json "colours"), so they look the same whatever the theme.
