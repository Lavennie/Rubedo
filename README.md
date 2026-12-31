# Rubedo

Make videos from your pictures, clips and music, then bring them to life with animated effects: fire,
rain, glow, characters, transitions and a few hundred more. Free to use, and your files stay on your
computer.

## Get started (Windows)
1. **Install Python** (64-bit, 3.10 or newer) from [python.org](https://www.python.org/downloads/windows/).
   The default options are fine.
2. **Download Rubedo:** on the [releases page](https://github.com/Lavennie/Rubedo/releases/latest), get
   `Rubedo-x.y.z.zip` (not "Source code").
3. **Unzip it** anywhere you like, for example in your Documents.
4. **Double-click `Rubedo.exe`** in the `Rubedo` folder.

The first start takes a few minutes, because Rubedo downloads what it needs into its own folder. The
loading screen shows how far it is. Later starts are quick.

Windows may warn you the first time, because the program is not signed: choose **More info**, then
**Run anyway**. For a desktop icon, right-click `Rubedo.exe` and create a shortcut (do not move the file).

You need a graphics card with OpenGL 3.3, which nearly every computer from the last ten years has. If the
preview says it cannot draw, update your graphics driver.

## Updating
Rubedo tells you when there is a newer version, on the loading screen and at the top of its window. It
never updates on its own. When you want to, either:
- choose **Help > Update**: it offers to save your work, updates, and opens your project again, or
- close Rubedo and double-click `update.bat` in its folder.

Your settings, themes and projects are kept, and so are effects and transitions you added yourself. If
you changed a file that came with Rubedo, your copy is saved in `userdata/update_backup/`. Projects and
settings from version 1.0.0 onwards open in every later version.

## Your privacy
Rubedo goes online only to download its parts on the first start (and after updates that need new ones),
to ask GitHub for the newest version number when it starts, and when you click a link. It sends nothing
about you or your work. The version check can be turned off in **Settings > General**. (The optional
speech recognition for lyrics downloads its model the first time you use it.)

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
- **Speech recognition** is experimental and needs an extra package; see DEVELOPING.md.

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

### Black holes and sound
Several **Black & White Hole** effects act together: they bend each other's light, and "Holes circle
each other" makes them orbit. "Works on its own" takes one out.

**Sound Reactive** effects move with the music of your project (add it in the Video editing tab; without
sound they follow a demo beat). Every other effect has **Follows sound**, which ties its strength to the
loudness, the bass, middle or high tones, or the beat.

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

### Opening files
Opening a file makes the picture the size of that file, with its length and frame rate. The preview
plays the sound and export can include it. Projects keep pictures inside the project file and link to
video and sound files.


## Settings (Ctrl+,)
- **General:** text size, how many files **File > Open recent** lists, how solid the handles are, whether
  to look for new versions, and an extra folder each for your own effects and themes. Those folders can be
  anywhere, so they survive even if you delete Rubedo.
- **Themes:** Rubedo (the default), Dark, Light, Graphite, Amethyst, Emerald, Ocean, Slime, Blossom and
  Wheat Field. **New variant…** builds on the chosen theme: shift its colours and change only the ones you
  want. **New copy…** duplicates a theme.
- **Shortcuts:** several sets, one active. Copy "Default" to make your own. Ctrl+C / X / V copies
  keyframes, clips or effects (whatever you clicked last), V turns the selected effects on and off, I / O
  mark the start and end of a section.
- **Favorite effects:** which effects are on the toolbar, and in which groups.

## If something goes wrong
- Messages are written to `userdata/log.txt`, and those of the first start to `userdata/setup.log`.
- If the app no longer starts, delete the `.venv` folder inside `Rubedo` and start again: it downloads its
  parts afresh. Your work is not in there.
- To remove Rubedo, delete its folder. Copy `userdata` first if you want to keep your settings and themes.

## Make your own
You can add your own effects and transitions: see
[DEVELOPING.md](https://github.com/Lavennie/Rubedo/blob/HEAD/DEVELOPING.md). On macOS or Linux (not
tested), run `python -m pip install -r requirements.txt` and then `python main.py`.

---
Made by [Lavennie](https://lavennie.github.io/). © 2026 Lavennie. All rights reserved.
