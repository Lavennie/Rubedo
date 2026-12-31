# Developing Rubedo

## Run and test
`python -m pip install -r requirements.txt`, then `python main.py`. Tests: `python -m unittest discover tests`.

Speech recognition for lyrics is optional and untested: `pip install faster-whisper` into the app's `.venv`.

## Make a release
1. Commit your work.
2. Run `release.bat` and type the version (for example `1.1.0`). If the app still has another number, it
   asks before writing yours into `rubedo/__init__.py`; commit that change too.
3. On GitHub, draft a new release with the tag `v1.1.0`, attach `dist/Rubedo-1.1.0.zip` and publish it.

The updater needs the tag to match the zip's version, and the zip to be named `Rubedo...zip`.

`Rubedo.exe` is built from `launcher/` with `launcher/build.sh` (MinGW). The version shown in the file's
Windows properties is the one at the time it was built. `launcher/draw_art.py` draws the icon and the
loading screen.

## Keeping old files working
Whatever v1.0.0 or later saved must open in every later version.
- A new setting or property only needs a sensible default.
- Renaming or changing the meaning of something saved: raise the number in `rubedo/formats.py` and add an
  upgrade step there.
- Do not remove or rename effects, their properties or choice options; add new choices at the end.
- Never regenerate `tests/data/v1.0.0`; `tests/test_compatibility.py` checks against it.

## Black holes and sound
`"together": [property ids]` in `effect.json` gives the shader `all_count` and `all_<id>[i]`, and
`"intro": [ids or seconds]` lists the build-up. Effects with `"audio": true` can use `u_level`, `u_bass`,
`u_mid`, `u_treble`, `u_beat`, `heard_spec(x)`, `heard_wave(x)` and `heard_past(x, age)`.

### Add a transition
Make `transitions/my_transition/` with `transition.json` (`name`, `order`, `params` like for effects)
and `transition.glsl`, then press F5:
```glsl
vec4 transition(vec2 uv) { return mix(from_(uv), to_(uv), u_progress); }
```
(See the shipped ones. A Python `transition.py` with `apply(a, b, progress, p)` works too, on the processor.)

## Add an effect
Create `effects/my_effect/` with two files, then press F5 in the app.

`effect.json`
```json
{
  "name": "Spot",
  "category": "Light",
  "description": "A coloured spot.",
  "icon": "🔦",
  "order": 40,
  "params": [
    {"id": "color", "label": "Color", "type": "color", "default": "#ffcc66"},
    {"id": "radius", "label": "Radius", "min": 0.02, "max": 1, "default": 0.25},
    {"id": "x", "label": "Center X", "min": 0, "max": 1, "default": 0.5},
    {"id": "y", "label": "Center Y", "min": 0, "max": 1, "default": 0.5}
  ],
  "handles": [
    {"type": "point", "x": "x", "y": "y", "label": "Center"},
    {"type": "radius", "param": "radius", "center": ["x", "y"], "label": "Radius"}
  ]
}
```
- `category`: submenu in the Effects menu (a new name makes a new group, `"Group/Sub"` nests). `icon`: emoji or image file.
- Parameter `type`: `float` (default), `int`, `bool`, `choice` (with `options`), `color`, `field`, `warp`.
  `"integrate": true` also gives the shader `t_<id>`, the running total, for speeds.
- A `choice` parameter can have `"sets"`, one `{"param_id": value}` per option, applied when that
  option is picked (for example, default colours for each kind of flower).
- Every effect also gets `strength`, a mask, timing and looping automatically.

`effect.glsl`
```glsl
vec3 effect(vec2 uv) {                 // uv: (0,0) is the top left corner
    float d = length((uv - vec2(p_x, p_y)) * vec2(u_res.x / u_res.y, 1.0));
    return tex(uv) + p_color * smoothstep(p_radius, 0.0, d);
}
```
Each parameter is a uniform `p_<id>`. Helper functions are in `rubedo/shaders.py`. A Python `effect.py`
with `apply(image, p, ctx)` works too, but runs on the processor; it runs with your permissions,
so only add ones you trust.

### Handles
Any numeric property can get a handle by naming it in `handles`:

| type | keys | drags |
|---|---|---|
| `point` | `x`, `y` | a spot |
| `radius` | `param`, `center`, `unit` | a circle |
| `distance` | `param`, `center`, `unit` | a dashed circle |
| `angle` | `param`, `center`, `zero` | a direction or twist, degrees clockwise |
| `level` | `param` | a horizontal line, such as a horizon or water level |
| `line` | `start: [x, y]`, `end: [x, y]` | a line with two ends |
| `field` | `param` | an energy field |
| `warp` | `param` | liquify strokes |

`center` is `[x id, y id]` (left out: middle of the picture). `unit` is `height` (default), `halfmax`
or `halfaxes`.
