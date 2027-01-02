"""The video editing tab."""
import os

from PySide6.QtCore import Qt, QTimer
from PySide6.QtWidgets import (QWidget, QVBoxLayout, QSplitter, QScrollArea, QMenu, QInputDialog,
                               QMessageBox, QFileDialog, QCheckBox)

from .. import PROJECT_EXTS
from ..curves import MIN_LEN, Track
from ..edit import lyrics, sound
from ..edit.model import Clip, AUDIO_EXT, KIND_PROPS, PROPS, fits
from ..media import IMAGE_EXT, VIDEO_EXT
from ..model import Project, make_clip, clip_fps
from .canvas import Canvas
from .clip_panel import ClipPanel
from .clipdoc import ClipDocument
from .curve_editor import CurveEditor
from .edit_dialogs import ProjectDialog, LyricsDialog, run_busy
from .edit_timeline import TimelinePanel
from .handles import ClipHandles
from .timeline import DopeSheet


class _Raw:
    """A project seen without its effects (to preview the edit alone)."""

    def __init__(self, project):
        self.project = project

    def __getattr__(self, name):
        return [] if name == "layers" else getattr(self.project, name)


class EditorRenderer:
    def __init__(self, renderer):
        self.renderer, self.effects_on = renderer, True

    @property
    def errors(self):
        return {**getattr(self.source, "errors", {}), **self.renderer.errors}

    def render(self, project, t, size=None, live=None):
        self.source = project.source
        return self.renderer.render(project if self.effects_on else _Raw(project), t, size)


class EditorPage(QWidget):
    def __init__(self, window):
        super().__init__()
        self.window, self.doc = window, window.doc
        self.transitions = window.transitions
        self.clip_doc = ClipDocument(self.doc, self.retime)
        self.preview_renderer = EditorRenderer(window.renderer)
        self.canvas = Canvas(self.doc, self.preview_renderer)
        self.canvas.setMinimumSize(240, 160)
        self.canvas.overlay = ClipHandles(self.canvas, self)
        self.panel = ClipPanel(self)
        self.timeline_panel = TimelinePanel(self)
        self.timeline = self.timeline_panel.view
        self.sheet, self.curve = DopeSheet(self.clip_doc), CurveEditor(self.clip_doc)
        for view in (self.sheet, self.curve):
            view.setFocusPolicy(Qt.ClickFocus)

        preview = QWidget()
        column = QVBoxLayout(preview)
        column.setContentsMargins(0, 0, 0, 0)
        column.addWidget(self.canvas, 1)
        self.show_effects = QCheckBox("Preview with the post processing effects")
        self.show_effects.setChecked(True)
        self.show_effects.toggled.connect(self.set_effects)
        column.addWidget(self.show_effects)
        top = QSplitter(Qt.Horizontal)
        top.addWidget(preview)
        top.addWidget(self.panel)
        top.setStretchFactor(0, 1)
        top.setSizes([900, 360])

        scroll = QScrollArea()
        scroll.setFrameShape(QScrollArea.NoFrame)
        scroll.setWidget(self.sheet)
        scroll.setWidgetResizable(True)
        scroll.setHorizontalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        scroll.setVerticalScrollBarPolicy(Qt.ScrollBarAlwaysOn)
        self.keyframes = QSplitter(Qt.Horizontal)
        self.keyframes.addWidget(scroll)
        self.keyframes.addWidget(self.curve)
        self.keyframes.setSizes([650, 650])

        main = QSplitter(Qt.Vertical)
        main.addWidget(top)
        main.addWidget(self.timeline_panel)
        main.addWidget(self.keyframes)
        main.setStretchFactor(0, 1)
        main.setSizes([430, 260, 190])
        layout = QVBoxLayout(self)
        layout.setContentsMargins(4, 4, 4, 4)
        layout.addWidget(main)

        self.canvas.file_dropped.connect(lambda p: self.add_files([p]))
        self.doc.changed.connect(self.refresh)
        self.doc.structure.connect(self.refresh)
        self.doc.time_changed.connect(self.on_time)

    def update_scrollbars(self):
        if hasattr(self, "timeline_panel"):       # not while it is being built
            self.timeline_panel.update_scrollbars()

    def set_effects(self, on):
        self.preview_renderer.effects_on = on
        self.canvas.refresh()

    def on_time(self):
        if self.window.playing:
            self.timeline.follow()
        self.timeline.update()

    def refresh(self):
        self.update_scrollbars()
        self.timeline.update()

    def composer(self):
        return self.doc.project.source

    @property
    def project(self):
        return self.doc.project

    def done(self, merge=None):
        """After any edit: the video length follows, and one undo step is recorded."""
        doc = self.doc
        if doc.project.timeline is None:
            return
        doc.project.sync_duration()
        doc.time = min(doc.time, doc.project.duration)
        doc.changed.emit()
        doc.commit(merge)
        self.window.update_state()

    def selected(self):
        return self.clip_doc.selected_clips()

    def ensure_project(self, size=None, fps=30):
        if self.project.source is None:
            width, height = size or (1920, 1080)
            self.window.set_project(Project.new(width, height, fps, transitions=self.transitions))

    # -- adding ---------------------------------------------------------------------
    def add_dialog(self):
        media = " ".join(f"*{e}" for e in IMAGE_EXT + VIDEO_EXT + AUDIO_EXT)
        paths, _ = QFileDialog.getOpenFileNames(self, "Add media", self.window.settings.folder_for("open"),
                                                f"Images, video and sound ({media});;All files (*)")
        if paths:
            self.window.settings.used("open", paths[0])
            self.add_files(paths)

    def add_files(self, paths, track=None, start=None):
        """Without a time, pictures and video follow each other and sound starts at the playhead."""
        failed, added = [], []
        for path in paths:
            if path.lower().endswith(PROJECT_EXTS):
                self.window.open_path(path)
                return
            try:
                clip, size = run_busy(self, "Reading the file…", lambda: make_clip(path))
                if clip.kind == "video":           # read the sound now, so playing starts at once
                    run_busy(self, "Reading the sound…", lambda: sound.decode(clip.path))
                self.ensure_project(size, max(1, min(120, round(clip_fps(path))))
                                    if clip.kind == "video" else 30)
            except Exception as e:
                failed.append(f"{os.path.basename(path)}: {e}")
                continue
            at = start
            if at is None and clip.kind == "audio":
                at = self.doc.time
            self.project.timeline.place(clip, track, at)
            added.append(clip)
            if start is not None:
                start = clip.end
        if added:
            self.doc.clip_sel = [c.uid for c in added]
            self.done()
        if failed:
            QMessageBox.warning(self, "Could not add", "\n".join(failed))

    def add_text(self, track=None, start=None, lane=0):
        self.ensure_project()
        tl = self.project.timeline
        clip = Clip("text", duration=3.0, text="Your text", name="Your text", lane=lane)
        start = self.doc.time if start is None else start
        if track is None:          # on top of the pictures, sharing a track with other text
            clip.lane = 0
            top = next((t for t in tl.tracks if t.kind == "video"), None)
            usable = top and all(c.kind == "text" for c in top.clips) \
                and abs(top.free_start(clip, 0, start) - start) < 1e-6
            track = top if usable else tl.add_track("video")
        tl.place(clip, track, start)
        self.doc.clip_sel = [clip.uid]
        self.done()
        self.focus_text()

    def focus_text(self):
        def focus():
            edit = self.panel.text_edit      # looked up late: the panel may have been rebuilt
            if edit:
                edit.setFocus()
                edit.selectAll()
        QTimer.singleShot(0, focus)

    def add_track(self, kind):
        self.ensure_project()
        track = self.project.timeline.add_track(kind)
        self.done()
        return track

    # -- editing ----------------------------------------------------------------------
    def split(self, at=None):
        """Splits the selected clips at the playhead; with none selected, every clip there."""
        if not self.project.timeline:
            return
        t = self.doc.time if at is None else at
        clips = self.selected() or self.project.timeline.clips()
        made = [r for r in (self.project.timeline.split(c, t) for c in list(clips)) if r]
        if made:
            self.doc.clip_sel = [c.uid for c in made]
            self.done()
        else:
            self.window.statusBar().showMessage(
                "Move the playhead inside a clip (outside a transition between two) to split it", 4000)

    def join(self):
        clips = self.selected()
        tl = self.project.timeline
        if not tl:
            return
        if len(clips) == 1:        # join with what follows (or came before) on the same track
            track = tl.find(clips[0].uid)[0]
            later = [c for c in track.in_lane(clips[0].lane) if c.start > clips[0].start]
            earlier = [c for c in track.in_lane(clips[0].lane) if c.start < clips[0].start]
            clips = clips + (later[:1] or earlier[-1:])
        groups = {}
        for c in clips:        # any clips of one kind join, wherever they came from
            track = tl.find(c.uid)[0]
            kind = ("lyrics", id(track), c.lane) if track.kind == "lyrics" else (track.kind,)
            groups.setdefault(kind, []).append(c)
        result = []
        for group in groups.values():
            if len(group) > 1:
                result += tl.join(group, self.project.fps)
        if result:
            self.doc.clip_sel = [c.uid for c in result]
            self.done()
        else:
            self.window.statusBar().showMessage("Select two or more clips of the same kind to join them", 4000)

    def unjoin(self, clip=None):
        clips = [clip] if clip else self.selected()
        made = [c for x in clips if x.children for c in self.project.timeline.unjoin(x)]
        if made:
            self.doc.clip_sel = [c.uid for c in made]
            self.done()
        else:
            self.window.statusBar().showMessage("Select a joined clip to take it apart", 4000)

    def delete(self):
        clips = self.selected()
        if clips:
            self.project.timeline.remove(clips)
            self.doc.clip_sel = []
            self.done()

    def duplicate(self):
        made = []
        for clip in self.selected():
            track = self.project.timeline.find(clip.uid)[0]
            copy = clip.copy()
            copy.start = track.free_start(copy, copy.lane, clip.end)
            track.clips.append(copy)
            track.sort()
            made.append(copy.uid)
        if made:
            self.doc.clip_sel = made
            self.done()

    def separate_audio(self, clip):
        samples = run_busy(self, "Reading the sound…", lambda: sound.samples(clip))
        if not len(samples):
            QMessageBox.information(self, "No sound", "This video has no sound.")
            return
        twin = clip.copy()
        twin.kind, twin.transition, twin.transition_out = "audio", "", ""
        twin.tracks = {k: v for k, v in twin.tracks.items() if k in ("volume", "speed")}
        self.project.timeline.place(twin, None, clip.start)
        clip.track(self.clip_doc.effects["clip.video"].param("volume")).keys = []
        clip.tracks["volume"].value = 0
        self.done()

    def move_to(self, clip, start):
        track = self.project.timeline.find(clip.uid)[0]
        clip.start = track.free_start(clip, clip.lane, max(0.0, start), overlap=True)
        track.sort()

    def set_singer(self, clip, lane):
        if clip.lane != lane:
            track = self.project.timeline.find(clip.uid)[0]
            clip.start = track.free_start(clip, lane, clip.start)
            clip.lane = lane
            track.sort()

    def settle(self, clips):
        """After dragging: clips may cover each other (a transition) but never three, or hide."""
        tl = self.project.timeline
        waiting = sorted(clips, key=lambda c: c.start)
        while waiting:
            clip = waiting.pop(0)
            track = tl.find(clip.uid)[0]
            clip.start = track.free_start(clip, clip.lane, clip.start, ignore=waiting, overlap=True)
        for track in tl.tracks:
            track.sort()

    def limits(self, clip):
        """(earliest start, latest end, latest start, earliest end) that the neighbours allow.

        Neighbours may be covered partly (that is a transition), never completely."""
        track = self.project.timeline.find(clip.uid)[0]
        others = track.in_lane(clip.lane)
        others = sorted((c for c in others if c is not clip), key=lambda c: c.start)
        before = [c for c in others if c.start < clip.start]
        after = [c for c in others if c.start >= clip.start]
        gap = 1 / self.project.fps
        inf = float("inf")
        if track.kind == "lyrics":
            return (max((c.end for c in before), default=0.0), min((c.start for c in after), default=inf),
                    inf, 0.0)
        lo = max(before[-1].start + gap if before else 0.0, before[-2].end if len(before) > 1 else 0.0)
        hi = min(after[0].end - gap if after else inf, after[1].start if len(after) > 1 else inf)
        latest_start = after[0].start - gap if after and after[0].start < clip.end - 1e-6 else inf
        earliest_end = before[-1].end + gap if before and before[-1].end > clip.start + 1e-6 else 0.0
        if before and after:            # the two transitions may not run into each other
            lo = max(lo, min(before[-1].end, clip.start) if after[0].start < before[-1].end else lo)
            if before[-1].end > after[0].start:
                lo, hi = max(lo, clip.start), min(hi, clip.end)
        return lo, hi, latest_start, earliest_end

    def trim_state(self, clip):
        return (clip.start, clip.duration, clip.src_in, self.limits(clip),
                {k: [key.t for key in v.keys] for k, v in clip.tracks.items()})

    def trim(self, clip, edge, t, state):
        """Drags one end of a clip; `state` is how it was when the drag began."""
        start, duration, src_in, (lo, hi, latest_start, earliest_end), times = state
        speed = clip.tracks.get("speed")
        rate = (speed.value if speed and not speed.animated else 100) / 100
        shortest = max(MIN_LEN, 1 / self.project.fps)
        if edge == "start":
            end = start + duration
            if clip.media_duration:
                lo = max(lo, start - src_in / rate)
            new = max(lo, min(t, end - shortest, latest_start))
            clip.start, clip.duration = new, end - new
            if clip.media_duration:
                clip.src_in = max(0.0, src_in + (new - start) * rate)
            for pid, old in times.items():          # keyframes stay where they are on the timeline
                for key, was in zip(clip.tracks[pid].keys, old):
                    key.t = was - (new - start)
        else:
            if clip.media_duration:
                hi = min(hi, clip.start + max(shortest, (clip.media_duration - clip.src_in) / rate))
            clip.duration = max(shortest, min(max(t, earliest_end), hi) - clip.start)
        self.doc.project.sync_duration()
        self.doc.changed.emit()

    def stretch_state(self, clip):
        """How things were when a time stretch began. Dragging the end of one of several selected
        clips stretches all of them; otherwise only that clip."""
        chosen = self.selected()
        group = chosen if len(chosen) > 1 and clip in chosen else [clip]
        return {c: (c.start, c.duration, c.fade_in, c.fade_out, c.stretch,
                    {k: v.to_dict() for k, v in c.tracks.items()}) for c in group}

    def stretch(self, clip, edge, t, state):
        """Drags one end of a clip, playing the same content slower or faster. Several selected clips
        stretch as one block: gaps and overlaps between them scale too, so what touched still touches."""
        start, duration = state[clip][:2]
        if edge == "start":
            anchor = max(s + d for s, d, *_ in state.values())
            factor = (anchor - t) / (anchor - start)
        else:
            anchor = min(s for s, *_ in state.values())
            factor = (t - anchor) / (start + duration - anchor)
        low, high = self.stretch_range(state)
        factor = max(low, min(high, factor))
        if not self.stretch_fits(state, anchor, factor):     # as far as the other clips let it
            good, bad = 1.0, factor
            for _ in range(40):
                middle = (good + bad) / 2
                if self.stretch_fits(state, anchor, middle):
                    good = middle
                else:
                    bad = middle
            factor = good
        for c, saved in state.items():
            self.stretch_clip(c, saved, anchor, factor)
        self.doc.project.sync_duration()
        self.doc.changed.emit()

    def stretch_range(self, state):
        """The smallest and largest stretch that every clip can take."""
        shortest = max(MIN_LEN, 1 / self.project.fps)
        low, high = 0.0, float("inf")
        for c, (_, duration, _, _, scaled, saved) in state.items():
            if "speed" in KIND_PROPS[c.kind]:          # the speed stays within what it can be
                speed = saved.get("speed")
                track = Track.from_dict(speed) if speed else Track(PROPS["speed"].default)
                values = [k.v for k in track.keys] or [track.value]
                least, most = PROPS["speed"].bounds
                low, high = max(low, max(values) / most), min(high, min(values) / least)
            else:
                low, high = max(low, 0.1 / scaled), min(high, 10.0 / scaled)
            low = max(low, shortest / duration)
        return min(low, 1.0), max(high, 1.0)

    def stretch_fits(self, state, anchor, factor):
        for c, (start, duration, *_) in state.items():
            track = self.doc.project.timeline.find(c.uid)[0]
            begin, length = anchor + (start - anchor) * factor, duration * factor
            others = [o for o in track.clips if o not in state and o.lane == c.lane]
            if begin < -1e-6:
                return False
            if track.kind == "lyrics":                 # lines never cover each other
                if any(o.start < begin + length - 1e-6 and o.end > begin + 1e-6 for o in others):
                    return False
            elif not fits(begin, length, others):
                return False
        return True

    def stretch_clip(self, clip, saved, anchor, factor):
        start, duration, fade_in, fade_out, scaled, tracks = saved
        clip.tracks = {k: Track.from_dict(v) for k, v in tracks.items()}
        timed = "speed" in KIND_PROPS[clip.kind]
        speed = clip.track(PROPS["speed"]) if timed else None
        for pid, track in clip.tracks.items():
            for key in track.keys:
                key.t *= factor
                rate = factor * (factor if pid == "speed" else 1.0)
                key.left_slope /= rate
                key.right_slope /= rate
            for span in track.loops:
                span.start, span.end, span.period = span.start * factor, span.end * factor, span.period * factor
        if timed:
            for key in speed.keys:
                key.v = PROPS["speed"].clamp(key.v / factor)
            speed.value = PROPS["speed"].clamp(speed.value / factor)
        else:
            clip.stretch = scaled * factor
        clip.fade_in, clip.fade_out = fade_in * factor, fade_out * factor
        clip.duration = duration * factor
        clip.start = max(0.0, anchor + (start - anchor) * factor)

    def set_length(self, clip, value):
        self.trim(clip, "end", clip.start + value, self.trim_state(clip))

    def set_src_in(self, clip, value):
        clip.src_in = max(0.0, min(value, clip.media_duration - 0.05))
        speed = clip.tracks.get("speed")
        rate = (speed.value if speed and not speed.animated else 100) / 100
        clip.duration = min(clip.duration, max(0.05, (clip.media_duration - clip.src_in) / rate))

    def retime(self, clip, factor):
        """The speed changed: the clip gets longer or shorter, later clips make room."""
        track = self.project.timeline.find(clip.uid)[0]
        later = sorted((c for c in track.in_lane(clip.lane) if c is not clip and c.start >= clip.start),
                       key=lambda c: c.start)
        previous, was_end = clip, clip.end
        clip.duration = max(MIN_LEN, clip.duration * factor)
        for other in later:
            covered = max(0.0, was_end - other.start)
            was_end = other.end
            wanted = previous.end - min(covered, previous.duration / 2, other.duration / 2)
            if covered > 0 or other.start < wanted:
                other.start = wanted
            previous = other
        self.doc.project.sync_duration()
        self.clip_doc.project.duration = clip.duration

    # -- tracks ------------------------------------------------------------------------
    def rename_track(self, track):
        name, ok = QInputDialog.getText(self, "Rename track", "Name:", text=track.name)
        if ok and name.strip():
            track.name = name.strip()
            self.done()

    def rename_singer(self, track, lane):
        name, ok = QInputDialog.getText(self, "Rename singer", "Name:", text=track.singers[lane]["name"])
        if ok and name.strip():
            track.singers[lane]["name"] = name.strip()
            self.done()
            self.panel.rebuild()

    def move_track(self, track, d):
        tracks = self.project.timeline.tracks
        i = tracks.index(track)
        j = max(0, min(len(tracks) - 1, i + d))
        tracks.insert(j, tracks.pop(i))
        self.done()

    def delete_track(self, track):
        if track.clips and QMessageBox.question(
                self, "Delete track", f"Delete '{track.name}' and its {len(track.clips)} clips?") \
                != QMessageBox.Yes:
            return
        self.project.timeline.tracks.remove(track)
        self.doc.clip_sel = [u for u in self.doc.clip_sel if u not in {c.uid for c in track.clips}]
        self.done()

    # -- menus -------------------------------------------------------------------------
    def clip_menu(self, pos, clip):
        menu = QMenu(self)
        act = self.window.actions_by_id
        for i in ("split", "join", "cut", "copy", "paste", "duplicate_effect", "delete",
                  "ripple_delete"):
            menu.addAction(act[i])
        if clip.children:
            menu.addAction(act["unjoin"])
        menu.addSeparator()
        chosen = self.selected()
        if clip.kind != "audio":
            for attr, title in (("transition", "Transition into this clip"),
                                ("transition_out", "Transition out of this clip")):
                sub = menu.addMenu(title)
                for tid, name in [("", "None")] + [(t.id, t.name) for t in self.transitions.values()]:
                    a = sub.addAction(name, lambda v=tid, attr=attr: self.set_all(chosen, attr, v))
                    a.setCheckable(True)
                    a.setChecked(getattr(clip, attr) == tid)
        for attr, name in (("fade_in", "Fade in"), ("fade_out", "Fade out")):
            a = menu.addAction(name, lambda attr=attr: self.set_all(
                chosen, attr, 0.0 if getattr(clip, attr) else 1.0))
            a.setCheckable(True)
            a.setChecked(getattr(clip, attr) > 0)
        if clip.kind == "video":
            menu.addAction("Separate the sound onto an audio track", lambda: self.separate_audio(clip))
        menu.exec(pos)

    def set_all(self, clips, attr, value):
        for c in clips:
            if attr.startswith("transition") and getattr(c, attr) != value:
                setattr(c, attr + "_params", {})
            setattr(c, attr, min(value, c.duration) if attr.startswith("fade") else value)
        self.done()
        self.panel.rebuild()

    def track_menu(self, pos, track, lane, t):
        menu = QMenu(self)
        act = self.window.actions_by_id
        menu.addAction(act["add_media"])
        menu.addAction("Add text here",
                       lambda: self.add_text(track if track and track.accepts("text") else None, t, lane))
        menu.addAction(act["import_lyrics"])
        sub = menu.addMenu("Add track")
        for kind, name in (("video", "Video / images / text"), ("audio", "Audio"), ("lyrics", "Lyrics")):
            sub.addAction(name, lambda k=kind: self.add_track(k))
        if track:
            menu.addSeparator()
            menu.addAction("Rename track…", lambda: self.rename_track(track))
            menu.addAction("Move track up", lambda: self.move_track(track, -1))
            menu.addAction("Move track down", lambda: self.move_track(track, 1))
            menu.addAction("Delete track", lambda: self.delete_track(track))
            if track.kind == "lyrics":
                menu.addSeparator()
                menu.addAction("Add singer", lambda: (track.add_singer(), self.done()))
                menu.addAction("Rename this singer…", lambda: self.rename_singer(track, lane))
                a = menu.addAction("Remove this singer and their lines",
                                   lambda: (track.remove_singer(lane), self.done()))
                a.setEnabled(len(track.singers) > 1)
        menu.exec(pos)

    # -- project --------------------------------------------------------------------------
    def project_settings(self):
        if self.project.timeline is None:
            self.window.new_project()
            return
        tl = self.project.timeline
        current = {"width": tl.width, "height": tl.height, "fps": self.project.fps,
                   "background": tl.background}
        def preview(color):
            tl.background = color
            self.doc.changed.emit()
        dialog = ProjectDialog(self, self.window.settings, current, preview=preview)
        accepted = dialog.exec()
        tl.background = current["background"]       # previewed only, until applied
        if accepted:
            self.apply_project_settings(dialog.values())
        else:
            self.doc.changed.emit()

    def apply_project_settings(self, v):
        project, tl = self.project, self.project.timeline
        if (v["width"], v["height"]) != tl.size:
            project.resize_canvas(v["width"], v["height"])
        tl.background = v["background"]
        project.fps = v["fps"]
        self.canvas.fit()
        self.window.canvas.fit()
        self.done()

    # -- lyrics -----------------------------------------------------------------------------
    def import_lyrics(self):
        self.ensure_project()
        tl = self.project.timeline
        tracks = [t for t in tl.tracks if t.kind == "lyrics"]
        current = tl.find(self.doc.clip_sel[-1])[0] if self.doc.clip_sel else None
        dialog = LyricsDialog(self, tracks, current, self.doc.mark is not None,
                              bool(sound.audible(tl)))
        if not dialog.exec():
            return
        try:
            self.place_lyrics(dialog.lines, dialog.track.currentData(), dialog.method.currentData(),
                              self.doc.mark if dialog.range.currentData() == "mark" else None,
                              dialog.path.text())
        except Exception as e:
            QMessageBox.critical(self, "Could not import the lyrics", str(e))

    def place_lyrics(self, lines, track, method, section=None, path=""):
        project, tl = self.project, self.project.timeline
        longest = sum(lyrics.syllables(x["text"]) * 0.4 + 0.6 for x in lines)
        # without anything on the timeline to follow, give every line a comfortable length
        length = project.duration if tl.clips() else max(project.duration, longest)
        start, end = section or (0.0, length)
        note = ""
        if all(line["time"] is not None for line in lines):
            times = lyrics.timed(lines, start, end)
        elif method == "sound":
            def work():
                samples = project.song()
                if samples is None:
                    return lyrics.align_linear(lines, start, end), False
                return lyrics.align_audio(lines, samples, sound.RATE, start, end)
            times, found = run_busy(self, "Listening to the song…", work)
            if not found:
                note = "No singing could be picked out, so the lines were spread evenly."
        elif method == "whisper":
            def work():
                samples = project.song()
                import tempfile
                handle, wav = tempfile.mkstemp(suffix=".wav")
                os.close(handle)
                try:
                    sound.write_wav(wav, samples[int(start * sound.RATE):int(end * sound.RATE)])
                    words = lyrics.recognise(wav)
                finally:
                    os.remove(wav)
                return lyrics.align_words(lines, [(w, a + start, b + start) for w, a, b in words],
                                          start, end)
            times, matched = run_busy(self, "Recognising the words (the first time downloads a model)…", work)
            note = f"{matched} of {len(lines)} lines were recognised in the sound."
        else:
            times = lyrics.align_linear(lines, start, end)
        if track is None:
            track = tl.add_track("lyrics")
        made = lyrics.to_track(track, lines, times)
        self.doc.clip_sel = [made[0].uid] if made else []
        self.done()
        self.window.statusBar().showMessage(note or f"Added {len(made)} lines", 8000)
