# Rubedo

Version 1.0.0 (set in `rubedo/__init__.py`; also written into projects, settings and themes).

Makes videos from pictures, video and sound. It has two tabs (buttons at the top right):
**Video editing** puts the material together, **Post processing** adds animated effects on top.

## Run
Needs 64-bit Python 3.10 or newer (python.org) and a graphics card with OpenGL 3.3 (any from the last
ten years; update the driver if the preview says it cannot draw).

- **Windows:** double-click `Rubedo.exe`. It needs Python installed: it only finds it and runs `rubedo.pyw`
  without a console window. Keep it in the Rubedo folder (make a shortcut for the desktop). The exe is not
  signed, so Windows may warn the first time; its source is in `launcher/`. A loading screen
  stays up until the app opens. The first start also sets up `.venv` there (needs internet).
  Messages and errors go to `userdata/log.txt`, setup messages to `userdata/setup.log`.
- **Your own loading picture:** save it as `splash.png` next to `Rubedo.exe`, square, 480x480 or 960x960.
  Without it you get the blossom from `rubedo/assets/`.
  The bar and text are drawn over the bottom quarter.
- **The icon and that picture** are drawn by `launcher/draw_art.py`; `launcher/build.sh` rebuilds the exe.
- **Other systems, or manually:** `python -m pip install -r requirements.txt`, then `python main.py`

The app itself does not connect to the internet.

Pictures, effects and transitions are computed on the graphics card. Video decoding and encoding use
the processor. When the preview cannot keep up it draws at lower resolution while things move, and
sharpens when they stop. Export is always full quality.

## Video editing (Alt+1)
- **New project** (Ctrl+N): pick a template (YouTube HD, Shorts, TikTok, square, cinema...) or set the
  size, frame rate and background yourself. "Save as template" keeps your own.
- **Add media** (Ctrl+I) or drop files on the timeline: video, pictures, sound. **Add text** (T).
- **Tracks:** video/pictures/text, audio and lyrics. Higher tracks are drawn on top. H hides,
  M mutes. Right-click for track commands, double-click a name to rename.
- **Edit:** drag clips to move them, drag their ends to trim. **Split** (S) cuts at the playhead.
  **Join** (Ctrl+J) turns the selected clips into one clip, whatever they came from (Ctrl+Shift+J takes
  it apart again). Ctrl+click selects several. Delete removes, Shift+Delete also closes the gap,
  Ctrl+D duplicates. Q / W cut off the start / end at the playhead, Alt+Left/Right nudges by a frame.
- **Overlap** two clips on one track (drag one partly over the other) to get a transition lasting as
  long as they cover each other. Pick which one in "Comes in with" of the later clip.
- **On the preview:** drag the selected clip to move it, a corner to resize, the round knob to turn
  it (Shift: 15 degree steps, Alt: no snapping). H hides the handles.
- **Clip panel:** position, size, rotation, opacity, volume and speed. Each can be keyframed, with the
  curves under the timeline (same controls as for effects). A constant speed change makes the clip
  shorter or longer. Sound speeds up with it and changes pitch.
- **Fades and transitions** are set on the clip. "Comes in with" and "Leaves with" also work at the
  start or end of a clip that covers no other. Right-click a video to move its sound to an audio track.
- **Zoom:** Ctrl+wheel. Shift+wheel or middle-drag pans. Shift+drag on the ruler marks a section.

### Lyrics
Use **Import lyrics** (.txt or .lrc), one sung line per line:

```
<Ana>
First line
<Bor>
& sung at the same time as the line before
Next line
```

`<Name>` switches the singer. Without names the singer is "Singer 1" (lines starting with `&` go to
"Singer 2"). Each singer has a row, colour and height on screen, so lines may overlap.

Timing methods:
- **Follow the sound:** a rough guess from the energy in the voice range. It uses the audio tracks
  (else the videos' sound). Mark the sung part first to leave out intro and outro, then fix by dragging.
- **Spread evenly:** by line length.
- **Time stamps** like `[01:12.50]` in the file are used exactly.
- **Speech recognition** (optional, experimental, not tested): `pip install faster-whisper` into the
  app's `.venv`. The first use downloads a model from the internet; after that it runs locally.

### Add a transition
Make `transitions/my_transition/` with `transition.json` (`name`, `order`, `params` like for effects)
and `transition.glsl`, then press F5:
```glsl
vec4 transition(vec2 uv) { return mix(from_(uv), to_(uv), u_progress); }
```
(See the shipped ones. A Python `transition.py` with `apply(a, b, progress, p)` works too, on the processor.)

## Post processing (Alt+2)
Effects apply to the whole edited video.

1. Open an image, video or project (Ctrl+O, or drop it on the preview).
2. Add effects with **Find effect** (Ctrl+F), the favorite buttons, the **Effects** menu, **All effects**,
   or right-click the effect list. The menus are sorted into groups and subgroups. Find effect searches names, categories, descriptions and the
   styles inside an effect (try "glass", "rose", "explosion"). Effects apply top to bottom. Drag to
   reorder, drop one **onto** another to apply it to that effect, F2 to rename. Effects that play over time (explosions, reveals) need playback: press Space.
3. Change properties on the right: slider, number box, or **drag the name** left/right
   (Shift: fine, Ctrl: fast). Press the diamond to add a keyframe.
   The mouse wheel scrolls the panel; it changes a value only over a number box, never over a slider.
4. Export with Ctrl+E (MP4, WebM, MOV, AVI, GIF, PNG sequence).

### Effects on effects
Normally an effect works on the whole picture. It can instead work on what other effects drew:
- **Simple:** drag it onto another effect in the list. It is shown indented under it, moves,
  copies and is removed together with it. Right-click, "Apply to the whole picture" takes it out.
- **Several:** tick any effects under **Applies to** in the panel on the right. This is a list, not a
  group, so one effect can be used on many, and chains can be as long as you like.

"Change what it added" changes only what those effects drew. "Only inside its shape" and "Everywhere
except it" use their outline as an area instead.

**Hide it, use only its shape** (a 0 to 1 slider on the effect that has others applied to it, can be
animated) fades that effect out. Those applied to it still show only where it would be, or everywhere
else if they are set to "Everywhere except it".

### Animation
Effects that move have **Animation**: Animated, Still picture, and for those that build up first
(cracks, frames, spreading, summoning...) "Animated, without the wind-up".

### Black holes
Several **Black & White Hole** effects act together: they bend each other's light, shadows merge,
streams of matter cross between them, and "Holes circle each other" makes them orbit. They are drawn
together at the place of the first one in the list; blend, opacity, darkening and mask are taken from
it. "Works on its own" takes one out. Up to 8. For custom effects, `"together": [property ids]` in
`effect.json` gives the shader `all_count` and `all_<id>[i]`, and `"intro": [ids or seconds]` lists
the build-up.

### Sound reactive effects
**Sound Reactive** holds visualizers and effects driven by the sound of the project (add music in the
Video editing tab). Without sound they follow a built-in demo beat, so you can try them. Every other
effect also has **Follows sound**: its strength then moves with the loudness, bass, middle or high
tones, or the beat. Custom effects add `"audio": true` to `effect.json` and can use `u_level`,
`u_bass`, `u_mid`, `u_treble`, `u_beat`, `heard_spec(x)`, `heard_wave(x)` and `heard_past(x, age)`.

### Characters and decorations
**Characters** has chibi faces with changeable emotions, animals, slimes, monsters, shapes with faces,
accessories (glasses, hats, ears...) and silly happenings. Drag the point to place them; most can be
keyframed to move or change expression. **Manga & Horror** has borders and emotion symbols.

### Handles, energy fields and liquify
Many effects put handles on the picture: centres, radius circles, direction and twist arrows, the
mirror line. Drag them; double-click resets one; Shift snaps angles. H hides them.
- **Fire, water, wind, fog, smoke and others** have an *energy field*: click or drag on the picture to
  say where they act (dragging also gives a direction). Drag a dot to move it, Shift+drag to aim it,
  wheel over it to size it, right-click to remove it. With nothing placed the effect is everywhere.
- **Liquify:** drag on the picture (push, twirl, bloat, pinch, restore). Keyframe Amount or Strength, or
  set Play to loop it.

Fields and brush strokes themselves do not take keyframes; everything else about those effects does.

### Colours
Every colour field opens a picker with a wheel, 2D boxes and sliders in HSV, HSL, RGB, OKLCH, CIE Lab
or CMYK. The star button lists your **saved colours** (also managed in Settings). The drop button is
an **eyedropper** for any pixel on any screen, including other programs: click to take it, Esc cancels.
Colours can be keyframed like numbers.

### Selecting several things
- **Effects:** Ctrl/Shift+click in the list. Shared properties, timing, loops and mask painting
  then apply to all of them.
- **Properties:** Ctrl/Shift+click their names (panel or timeline).
- **Keyframes:** drag a box, or Ctrl+click. Move, delete and change curve type together.
- When the selected effects or keyframes have different values, the field says
  **multiple values**. Typing a number sets all of them.

**Delete** removes effects if you last clicked in the effect list, otherwise the selected keyframes.

### Timeline and curves
- **Zoom:** Ctrl+wheel (or Ctrl+= / Ctrl+-, fit with Ctrl+Shift+0). Shift+wheel, middle-drag or the
  scrollbar pans.
- **Loop a part:** drag in the thin strip under the time labels, or Shift+drag in the ruler, then
  choose what should loop. This never selects keyframes. Ctrl+L loops the marked part, Esc clears it.
- **Active (on)** row: when the effect runs. It can have several ranges, each with repeat and ping-pong.
- Double-click a curve to add a key. Right-click a key to set both sides, the left or the right side.
- **Generate curve** (Ctrl+G) fills the selected properties with a shape (sine, triangle, sawtooth,
  steps, random and more).
- Animated properties have coloured names; non-animated curves are grey.

### Mask
Press B and paint. Right mouse erases, `[` `]` or Ctrl+wheel change the radius. To animate, press M,
move the playhead and paint the new shape. Each mask keyframe can shift or teleport, with its own
speed and path (Mask panel or right-click).

### Video input
Opening a file makes the picture the size of that file, with its length and frame rate. The preview
plays the sound and export can include it. Projects keep pictures inside the project file and link to
video and sound files.

## Settings (Ctrl+,)
- **General:** text size, the number of files in **File > Open recent**, handle opacity, and an **extra effects folder** and **extra themes folder**.
  These are loaded as well as the ones in the app, and can live anywhere, so they survive deleting the
  app. Something there replaces one with the same name. With an extra themes folder set, themes you
  save go into it, with their pictures.
- **Themes:** Rubedo (the default), Dark, Light, Graphite (neutral greys with one color), Amethyst,
  Emerald and Ocean (built on Graphite, like Rubedo), Slime, Blossom and Wheat Field. **New variant…** builds on the chosen theme:
  shift its hue, saturation and brightness (pictures shift too) and change only the colors you want.
  Those are marked ●, and ↺ takes them from the base again. **New copy…** duplicates a theme.
  "Based on" changes the base later.
- **Shortcuts:** several schemes, one active. Copy "Default" to make your own.
- **Favorite effects:** which effects are on the toolbar, and in which groups.

Your settings and themes are stored in the `userdata/` folder. Updating the app does not touch it
(add `userdata/` to `.gitignore`).

File dialogs start in the folder you used last for opening, saving or exporting. Projects are saved as
`.rubedo`.

Drop-down lists tick the chosen entry. In the property panels, the wheel over the striped right end
of a list steps through its choices; anywhere else it scrolls the panel. Characters have **Face shows**
(eyes and mouth, eyes only, mouth only).

## More shortcuts
Ctrl+X / C / V copies keyframes, clips or effects (whatever you clicked last). V turns the selected
effects on and off. I / O mark the start and end of a section. All of them can be changed in Settings.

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

## Tests
`python -m unittest discover tests` (run from the app folder)
