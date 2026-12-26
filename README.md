# LiveImageMaker

Makes videos from pictures, video and sound. It has two tabs (buttons at the top right):
**Video editing** puts the material together, **Post processing** adds animated effects on top.

## Run
Needs 64-bit Python 3.10 or newer (python.org).

- **Windows:** double-click `run.bat`. The first start installs the libraries (needs internet).
- **Manually:** `python -m pip install -r requirements.txt`, then `python main.py`

The app itself does not connect to the internet.

## Video editing (Alt+1)
- **New project** (Ctrl+N): pick a template (YouTube HD, Shorts, TikTok, square, cinema...) or set the
  size, frame rate and background yourself. "Save as template" keeps your own.
- **Add media** (Ctrl+I) or drop files on the timeline: video, pictures, sound. **Add text** (T).
- **Tracks:** video/pictures/text, audio and lyrics. Higher tracks are drawn on top. H hides,
  M mutes. Right-click for track commands, double-click a name to rename.
- **Edit:** drag clips to move them, drag their ends to trim. **Split** (S) cuts at the playhead.
  **Join** (Ctrl+J) merges pieces of the same file, or closes the gap between different clips.
  Ctrl+click selects several. Delete removes, Ctrl+D duplicates.
- **Clip panel:** position, size, rotation, opacity, volume and speed. Each can be keyframed, with the
  curves under the timeline (same controls as for effects). A constant speed change makes the clip
  shorter or longer. Sound speeds up with it and changes pitch.
- **Fades and transitions** are set on the clip. A transition blends from the clip that ends where
  this one begins. Right-click a video to move its sound to an audio track.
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
and `transition.py` with `apply(a, b, progress, p)`. `a` and `b` are the old and new picture as
premultiplied RGBA uint8 arrays; return one of the same shape. F5 reloads.

## Post processing (Alt+2)
Effects apply to the whole edited video.

1. Open an image, video or project (Ctrl+O, or drop it on the preview).
2. Add effects from the favorite buttons, the **Effects** menu, **All effects**, or right-click the
   effect list. They apply top to bottom. Drag to reorder, F2 to rename.
3. Change properties on the right: slider, number box, or **drag the name** left/right
   (Shift: fine, Ctrl: fast). Press the diamond to add a keyframe.
4. Export with Ctrl+E (MP4, WebM, MOV, AVI, GIF, PNG sequence).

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
video and sound files. Projects from earlier versions still open.

## Settings (Ctrl+,)
- **General:** theme and text size.
- **Themes:** copy a built-in theme (Dark, Light, Lavender, Slime) and change any colour, the curve
  colours and line styles (with palette generators), and background images and icons.
- **Shortcuts:** several schemes, one active. Copy "Default" to make your own.
- **Favorite effects:** which effects are on the toolbar, and in which groups.

Your settings and themes are stored in the `userdata/` folder. Updating the app does not touch it
(add `userdata/` to `.gitignore`). An old `hotkeys.json` is imported once as the scheme "Imported".

## Add an effect
Create `effects/my_effect/` with two files, then press F5 in the app.
Effect files are ordinary Python code that runs with your permissions, so only add ones you trust.

`effect.json`
```json
{
  "name": "Invert",
  "category": "Color",
  "description": "Inverts the colors.",
  "icon": "icon.svg",
  "order": 40,
  "params": [
    {"id": "amount", "label": "Amount", "min": 0, "max": 1, "default": 1}
  ]
}
```
- `category`: submenu in the Effects menu. `order`: position in the menu.
- `icon`: image file in the folder, or an emoji.
- Parameter `type`: `float` (default), `int`, `bool`, or `choice` (with `options`).
- Every effect also gets `strength`, a mask, timing and looping automatically.

`effect.py`
```python
def apply(image, p, ctx):
    # image: RGB uint8 numpy array. p: parameter values at this moment.
    # ctx.time: seconds since the active range began (loops). ctx.scale: multiply pixel sizes by this.
    # ctx.integrate("speed"): use for speeds that may be animated.
    return (image * (1 - p["amount"]) + (255 - image) * p["amount"]).astype("uint8")
```

## Tests
`python -m unittest discover tests` (run from the app folder)
