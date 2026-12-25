# LiveImageMaker

Turns a still image into a video using animated effects.

## Run
Needs 64-bit Python 3.10 or newer (python.org).

- **Windows:** double-click `run.bat`. The first start installs the libraries (needs internet).
- **Manually:** `python -m pip install -r requirements.txt`, then `python main.py`

The app itself does not connect to the internet.

## Use
1. Open an image (Ctrl+O, or drag it onto the preview).
2. Click an effect in the toolbar. Effects apply top to bottom in the list on the left.
3. Change properties on the right. To animate one, move the playhead, press the diamond button,
   move the playhead again and change the value.
4. In the curve editor: double-click adds a key, drag moves it, right-click picks
   Smooth / Linear / Hold / Free curves. Delete removes the selected key.
5. Press B to paint where the effect applies. Right mouse erases. `[` `]` or Ctrl+wheel: radius.
6. Loop: tick "Repeat" under Timing and loop. The first section of the curves then repeats.
7. Export video (Ctrl+E): MP4, WebM, MOV, AVI, GIF or PNG sequence.

| Key | Action |
|---|---|
| Space | Play / pause |
| , and . | Previous / next frame |
| Ctrl+Z / Ctrl+Y | Undo / redo |
| Wheel, middle drag, Ctrl+0 | Zoom, pan, fit |

The preview is limited to 960 px for speed; export uses the full size.

For a seamless loop with a moving ripple, use a whole number of waves per loop
(speed x loop length), or turn on ping-pong.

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
    # ctx.time: seconds (loops). ctx.scale: multiply pixel sizes by this.
    # ctx.integrate("speed"): use for speeds that may be animated.
    return (image * (1 - p["amount"]) + (255 - image) * p["amount"]).astype("uint8")
```

## Tests
`python -m unittest discover tests`
