# LiveImageMaker

Turns a still image into a video using animated effects. Works on still images and videos.

## Run
Needs 64-bit Python 3.10 or newer (python.org).

- **Windows:** double-click `run.bat`. The first start installs the libraries (needs internet).
- **Manually:** `python -m pip install -r requirements.txt`, then `python main.py`

The app itself does not connect to the internet.

## Use
1. Open an image, video or project (Ctrl+O, or drop it on the preview).
2. Add effects from the toolbar. They apply top to bottom. Drag to reorder, F2 to rename.
3. Change properties on the right: slider, number box, or **drag the name** left/right
   (Shift: fine, Ctrl: fast). Press the diamond to add a keyframe.
4. Export with Ctrl+E (MP4, WebM, MOV, AVI, GIF, PNG sequence).

### Selecting several things
- **Effects:** Ctrl/Shift+click in the list. Shared properties, timing, loops and mask painting
  then apply to all of them.
- **Properties:** Ctrl/Shift+click their names (panel or timeline). Dragging one name moves all of
  them, and their curves are shown together.
- **Keyframes:** drag a box, or Ctrl+click. Move, delete and change curve type together.

Click a single name to select only that one; click empty space to deselect.
With several effects selected, curves are coloured per effect (matching the squares in the effect
list) and each property has its own line style.

**Delete** (the Del key) removes effects if you last clicked in the effect list, otherwise the
selected keyframes. While the video plays you can drag the playhead on the time ruler.
Scrolling the right panel never changes a field that slides under a resting mouse.

### Curves
Double-click adds a key. Right-click a key to set **both sides, left side or right side** to
Smooth, Linear, Hold or Free. Free sides have handles; hold Alt while dragging to move both.

### Ranges and loops
- **Active (on)** row: when the effect runs. It can have several ranges. Drag a bar or its edges;
  right-click for repeat, ping-pong, add and delete.
- Each property (and the mask) can have its own **loop ranges**: right-click its row, or use
  "Loop for selected properties" on the right. A loop range repeats the part of the curve that
  begins at the range's start.

### Mask
Press B and paint. Right mouse erases, `[` `]` or Ctrl+wheel (down = larger) change the radius.
To animate: press M (mask keyframe), move the playhead, and paint the new shape. Painting at a new
time creates a keyframe. Each keyframe either **shifts** into the next shape (blobs move, turn,
scale, split and merge) or **teleports** (switches instantly; shown as a square). Set this in the
Mask panel or by right-clicking the keyframe.

For each keyframe you can also choose the **speed** of the change (Flow, Linear, Ease in, Ease out,
Ease in and out, Overshoot, Bounce) and the **path** (smooth curve through the keyframes, straight
lines, arc left or right). Flow is the default and does not slow down at middle keyframes. While
painting is on, the path is drawn on the picture.

### Video input
Length and frame rate follow the video. Export can keep its sound. The preview is silent.
Projects link to the video file rather than copying it.

### Shortcuts
Every command and its key are in `hotkeys.json` and shown beside the command in the menus.
Edit the file, then press Shift+F5. Use `""` for no key, or a list for several keys.
Missing entries or a missing file use the defaults. Mouse actions cannot be remapped.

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
  "toolbar": true,
  "order": 40,
  "params": [
    {"id": "amount", "label": "Amount", "min": 0, "max": 1, "default": 1}
  ]
}
```
- `category`: submenu in the Effects menu. `order`: position in menu and toolbar.
- `toolbar`: show a toolbar button. `icon`: image file in the folder, or an emoji.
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
`python -m unittest discover tests`
