"""Copy and paste, trimming and other quick edits behind the keyboard shortcuts."""
import copy

from . import keyops
from ..curves import PaintKey
from .document import MASK


def _clips_in_use(window):
    """The selected clips, or else whatever lies under the playhead."""
    editor, t = window.editor, window.doc.time
    chosen = editor.selected()
    timeline = window.doc.project.timeline
    if not chosen and timeline:
        chosen = [c for c in timeline.clips() if c.start < t < c.end]
    return chosen


# -- clipboard -------------------------------------------------------------------
def copy_selection(window):
    """Keyframes, clips or effects, whichever the last click was about. True if anything was."""
    editing = window.mode == "edit"
    doc = window.key_doc()
    if window.area == "keys" and doc.keys:
        layers = [l for l in doc.layers if any(s[0] is l for s in doc.keys)]
        start = min(k.t for _, _, k in doc.keys)
        window.clipboard = ("keys", [(layers.index(l), pid, k.t - start, copy.copy(k))
                                     for l, pid, k in doc.keys if l in layers])
        what = f"{len(doc.keys)} keyframe(s)"
    elif editing:
        clips = window.editor.selected()
        if not clips:
            return False
        start = min(c.start for c in clips)
        timeline = window.doc.project.timeline
        window.clipboard = ("clips", [(timeline.find(c.uid)[0], c.start - start, c.copy())
                                      for c in clips])
        what = f"{len(clips)} clip(s)"
    else:
        layers = window.doc.layers
        if not layers:
            return False
        window.clipboard = ("effects", [l.copy() for l in layers])
        what = f"{len(layers)} effect(s)"
    window.statusBar().showMessage(f"Copied {what}", 3000)
    return True


def cut(window):
    if not copy_selection(window):
        return
    kind = window.clipboard[0]
    if kind == "keys":
        keyops.delete(window.key_doc())
    elif kind == "clips":
        window.editor.delete()
    else:
        window.layers.remove()


def paste(window):
    if not window.clipboard:
        return
    kind, items = window.clipboard
    if kind == "keys":
        _paste_keys(window, items)
    elif kind == "clips" and window.mode == "edit":
        _paste_clips(window, items)
    elif kind == "effects" and window.mode == "effects" and window.doc.project.source is not None:
        doc = window.doc
        rows = doc.project.layers
        at = max(doc.selected) + 1 if doc.selected else len(rows)
        made = [l.copy() for l in items]
        rows[at:at] = made
        doc.select(at, list(range(at, at + len(made))))
        doc.commit()
    else:
        window.statusBar().showMessage("What was copied cannot be pasted here", 3000)


def _paste_keys(window, items):
    """At the playhead, into the same properties of the selected effects or clips."""
    doc = window.key_doc()
    targets = doc.layers
    sources = 1 + max(i for i, *_ in items)
    new = []
    for n, layer in enumerate(targets):
        effect = doc.effects.get(layer.effect_id)
        for i, pid, offset, key in items:
            if i != (n if sources > 1 else 0):
                continue
            t = doc.snap(min(doc.project.duration, doc.time + offset))
            if pid == MASK:
                if doc is window.doc:
                    made = layer.set_mask_key(t, key.mask, doc.tol)
                    made.transition, made.easing, made.path = key.transition, key.easing, key.path
                    new.append((layer, MASK, made))
                continue
            param = effect.param(pid) if effect else None
            if isinstance(key, PaintKey):
                if param and param.type == "warp" and doc is window.doc:
                    made = layer.set_paint_key(param, t, t, doc.tol, doc.aspect)
                    made.v, made.base = key.v, key.base
                    made.transition, made.easing, made.path = key.transition, key.easing, key.path
                    new.append((layer, pid, made))
                continue
            if not param or param.painted:
                continue
            made = layer.track(param).set_key(t, param.clamp(key.v), tol=doc.tol)
            made.left, made.right = key.left, key.right
            made.left_slope, made.right_slope = key.left_slope, key.right_slope
            new.append((layer, pid, made))
    if not new:
        window.statusBar().showMessage("Select something with the same properties to paste into", 3000)
        return
    doc.keys = new
    doc.changed.emit()
    doc.commit()


def _paste_clips(window, items):
    doc, timeline = window.doc, window.doc.project.timeline
    if timeline is None:
        return
    made = []
    for track, offset, original in items:
        clip = original.copy()
        home = track if track in timeline.tracks else None
        timeline.place(clip, home, window.doc.time + offset)
        made.append(clip.uid)
    doc.clip_sel = made
    window.editor.done()


# -- video editing ------------------------------------------------------------------
def trim_to_playhead(window, edge):
    """The start (or end) of the clips under the playhead moves to the playhead."""
    if window.mode != "edit":
        return
    editor, t = window.editor, window.doc.time
    done = False
    for clip in _clips_in_use(window):
        if clip.start < t < clip.end:
            editor.trim(clip, edge, t, editor.trim_state(clip))
            done = True
    if done:
        editor.done()


def ripple_delete(window):
    """Deletes clips and pulls everything after them on the same track back."""
    if window.mode != "edit":
        return
    editor, timeline = window.editor, window.doc.project.timeline
    chosen = editor.selected()
    if not chosen:
        return
    moved = []
    for clip in sorted(chosen, key=lambda c: c.start, reverse=True):
        track = timeline.find(clip.uid)[0]
        later = sorted((c for c in track.clips if c.lane == clip.lane and c.start > clip.start),
                       key=lambda c: c.start)
        timeline.remove([clip])
        if later:
            shift = later[0].start - clip.start
            for other in later:
                other.start -= shift
                moved.append(other)
    window.doc.clip_sel = []
    editor.settle([c for c in set(moved) if timeline.find(c.uid)[0] is not None])
    editor.done()


def nudge(window, frames):
    if window.mode != "edit":
        return
    editor = window.editor
    clips = sorted(editor.selected(), key=lambda c: c.start, reverse=frames > 0)
    for clip in clips:
        editor.move_to(clip, clip.start + frames / window.doc.project.fps)
    if clips:
        editor.done(("nudge", frames))


# -- both tabs -------------------------------------------------------------------------
def mark(window, edge):
    doc = window.key_doc()
    t, total = doc.time, doc.project.duration
    a, b = doc.mark or (0.0, total)
    if edge == "in":
        a, b = t, b if b > t else total
    else:
        a, b = a if a < t else 0.0, t
    other = window.doc if doc is not window.doc else window.editor.clip_doc
    if other.mark:                    # only one part is looped at a time
        other.mark = None
        other.changed.emit()
    doc.mark = (a, b) if b - a > 1e-6 else None
    doc.changed.emit()


def toggle_handles(window):
    on = not window.canvas.overlay.visible
    for canvas in (window.canvas, window.editor.canvas):
        canvas.overlay.visible = on
        canvas.update()
    window.statusBar().showMessage(f"Handles on the picture {'shown' if on else 'hidden'}", 3000)


def toggle_effect(window):
    doc = window.doc
    if window.mode != "effects" or not doc.layers:
        return
    on = not all(l.enabled for l in doc.layers)
    for layer in doc.layers:
        layer.enabled = on
    doc.structure.emit()
    doc.changed.emit()
    doc.commit()
