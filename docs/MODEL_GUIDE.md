# Jointed models: what to tie, and where

Put `<name>.behaviour.json` beside `<name>.glb`, then upload the .glb in the Studio. Name each moving object
`Part_<name>`. The file uses the .glb's axes: metres, +Y up, front +Z, left +X.

- `parts`: `name`, `pivot` [x,y,z] (the joint), `parent` (listed first), `only` (states it shows in).
- `states`: in rising order of `from` (mph). `pose` gives each part (or `model`, the whole thing) `rot` degrees,
  `swing` and `offset` (a repeating cycle), `lift` (model only). `cadence` [slow, fast] is cycles a second.
- `rules`: layers added on top of the state. `when` is any value in the model README, `part` is a part or `model`.
  `rotate` follows the value; `spin` plays once each time it comes on (`seconds`, `by`: value giving direction);
  `glow`; `show`; `grow` [at 0, at full].
- `colours`: e.g. paint, wheels.

## Best practice
| Model | Joints | Speed | Turning | DSC |
|---|---|---|---|---|
| Person or robot | head, arms, legs at each joint | stand, run, fly | head looks, body leans | roll or stumble |
| Animal | head, legs, tail | stand, walk, run | head looks, tail swings | skid or rear up |
| Aircraft | wings, flaps, propeller | taxi, fly | bank | roll |
| Vehicle | use `Tie_` names | spoiler, flames | wheels already steer | built-in slide |

Lamps: rear faces are tail and brake, outer corners indicators, low rear reversing.

## For a helper or agent
Inspect the model first. If a part's purpose, a speed, or which action should win is unclear, ask the owner.
Do not guess. A rule adds to the state; it should not replace it.
