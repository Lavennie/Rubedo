"""The video editor. Run with:  python -m unittest discover tests"""
import os
import tempfile
import unittest
import wave
from pathlib import Path

import cv2
import numpy as np

from test_app import app, picture, make_video, streams, settle

from PySide6.QtCore import Qt, QPointF
from PySide6.QtTest import QTest

from rubedo import export as exporter
from rubedo.edit import lyrics, sound, transitions
from rubedo.edit.model import Clip, Timeline, KIND_PROPS
from rubedo.model import Project, Layer, make_clip
from rubedo.plugins import discover
from rubedo.render import Renderer
from rubedo.ui import keyops
from rubedo.ui.edit_dialogs import ProjectDialog, LyricsDialog
from rubedo.ui.main_window import MainWindow, EFFECTS_DIR


def colour(value, w=64, h=36):
    return np.full((h, w, 3), value, np.uint8)


def image_clip(value, start=0.0, duration=2.0, **kw):
    return Clip("image", start, duration, image=colour(value), name=str(value), **kw)


def write_song(path, seconds=8.0, bursts=((1.0, 2.0), (3.0, 4.0), (5.5, 7.0))):
    """Tone bursts standing in for sung lines."""
    t = np.arange(int(seconds * sound.RATE)) / sound.RATE
    tone = sum(np.sin(2 * np.pi * f * t) for f in (440, 880, 1320)) * 6000
    gate = np.zeros(len(t))
    for a, b in bursts:
        gate[(t >= a) & (t < b)] = 1
    data = (tone * gate).astype(np.int16)
    sound.write_wav(path, np.column_stack([data, data]))


class Model(unittest.TestCase):
    def setUp(self):
        self.p = Project.new(64, 36, 10)
        self.tl = self.p.timeline
        self.video = self.tl.tracks[0]

    def frame(self, t, size=None):
        return self.p.source.frame(t, size)

    def add(self, clip, track=None, start=None):
        self.tl.place(clip, track or self.video, start)
        self.p.sync_duration()
        return clip

    def test_tracks_layer_and_transform(self):
        self.add(image_clip(50), start=0)
        top = self.tl.add_track("video")
        over = self.add(image_clip(200), top, 0)
        self.assertEqual(int(self.frame(1)[18, 32, 0]), 200)
        over.track(PROP("scale")).value = 50
        f = self.frame(1)
        self.assertEqual((int(f[18, 32, 0]), int(f[2, 2, 0])), (200, 50))
        over.track(PROP("x")).value = 50
        self.assertEqual(int(self.frame(1)[18, 62, 0]), 200)
        self.assertEqual(int(self.frame(1)[18, 8, 0]), 50)
        over.track(PROP("scale")).value, over.track(PROP("x")).value = 100, 0
        over.track(PROP("opacity")).value = 50
        self.assertAlmostEqual(int(self.frame(1)[18, 32, 0]), 125, delta=2)
        top.hidden = True
        self.assertEqual(int(self.frame(1)[18, 32, 0]), 50)
        self.assertEqual(self.frame(1, (32, 18)).shape, (18, 32, 3))

    def test_fades_and_transitions(self):
        a = self.add(image_clip(200), start=0)
        a.fade_in = 1.0
        self.assertAlmostEqual(int(self.frame(0.5)[0, 0, 0]), 100, delta=3)
        b = self.add(image_clip(20), start=2.0)
        found, errors = transitions.discover()
        self.assertEqual((len(found), errors), (19, []))
        for tid in found:
            b.transition, b.transition_len = tid, 1.0
            for t in (2.0, 2.25, 2.5, 2.75, 2.999):
                f = self.frame(t)
                self.assertEqual((f.shape, f.dtype), ((36, 64, 3), np.uint8), tid)
                self.assertEqual(self.p.source.errors, {}, tid)
            self.assertAlmostEqual(int(self.frame(2.999)[18, 32, 0]), 20, delta=4, msg=tid)
        b.transition = "cross_dissolve"
        self.assertAlmostEqual(int(self.frame(2.5)[0, 0, 0]), 110, delta=3)

    def test_split_join_and_free_space(self):
        a = self.add(image_clip(10, duration=4), start=0)
        a.track(PROP("x")).set_key(0, 0, "linear")
        a.track(PROP("x")).set_key(4, 40, "linear")
        right = self.tl.split(a, 1.0)
        self.assertEqual((a.duration, right.start, right.duration), (1.0, 1.0, 3.0))
        self.assertAlmostEqual(a.value("x", 1.0), 10, places=1)
        self.assertAlmostEqual(right.value("x", 0.0), 10, places=1)
        self.assertAlmostEqual(right.value("x", 3.0), 40, places=1)
        self.assertEqual(self.tl.join([a, right], 10), [a])
        self.assertEqual((a.duration, len(self.video.clips)), (4.0, 1))
        b = self.add(image_clip(20), start=1.0)          # occupied: goes to a free place
        self.assertTrue(b.start >= a.end - 1e-6 or b.end <= a.start + 1e-6)
        b.start = 7.0
        joined = self.tl.join([a, b], 10)                 # different pictures become one clip
        self.assertEqual((len(self.video.clips), len(joined)), (1, 1))
        one = joined[0]
        self.assertEqual((one.start, one.duration, len(one.children)), (0, 6.0, 2))
        self.assertEqual(int(self.frame(1.0)[18, 32, 0]), 10)
        self.assertEqual(int(self.frame(5.0)[18, 32, 0]), 20)
        parts = self.tl.unjoin(one)
        self.assertEqual([(c.start, c.duration) for c in self.video.clips], [(0, 4.0), (4.0, 2.0)])
        self.assertEqual(len(parts), 2)

    def test_overlapping_clips_make_a_transition(self):
        a = self.add(image_clip(200, duration=3), start=0)
        b = self.add(image_clip(20, duration=3), start=2.0)
        b.start, b.transition = 2.0, "cross_dissolve"
        self.assertAlmostEqual(int(self.frame(1.9)[18, 32, 0]), 200, delta=3)
        self.assertAlmostEqual(int(self.frame(2.5)[18, 32, 0]), 110, delta=4)
        self.assertAlmostEqual(int(self.frame(3.1)[18, 32, 0]), 20, delta=3)
        a.transition_out, a.transition_out_len = "cross_dissolve", 1.0   # the overlap wins
        self.assertAlmostEqual(int(self.frame(2.5)[18, 32, 0]), 110, delta=4)

    def test_speed(self):
        clip = Clip("video", 0, 4, media_duration=20, src_in=1)
        self.assertEqual(clip.source_time(2), 3)
        clip.track(PROP("speed")).value = 200
        self.assertEqual(clip.source_time(2), 5)
        clip.track(PROP("speed")).set_key(0, 100, "linear")
        clip.track(PROP("speed")).set_key(4, 300, "linear")
        self.assertAlmostEqual(clip.source_time(4), 9, delta=0.05)

    def test_text_and_lyrics_lanes(self):
        track = self.tl.add_track("lyrics")
        track.add_singer("Ana")
        for lane, text in ((0, "HELLO"), (1, "WORLD")):
            clip = Clip("text", 0, 2, text=text, lane=lane)
            clip.style = {"size": 16}
            self.add(clip, track, 0)
        self.assertEqual([c.start for c in track.clips], [0, 0])     # singers may overlap
        f = self.frame(1, (320, 180))
        self.assertTrue(f.max() > 200)
        self.assertEqual(self.p.source.errors, {})
        track.remove_singer(1)
        self.assertEqual(len(track.clips), 1)

    def test_save_load_and_old_projects(self):
        with tempfile.TemporaryDirectory() as d:
            video = os.path.join(d, "in.mp4")
            make_video(video)
            clip, size = make_clip(video)
            self.assertEqual(size, (160, 120))
            self.add(clip, start=0)
            rgba = np.zeros((36, 64, 4), np.uint8)
            rgba[:, :32] = (255, 0, 0, 255)
            logo = self.add(Clip("image", 0, 2, image=rgba), self.tl.add_track("video"), 0)
            logo.track(PROP("x")).set_key(0, 0)
            layer = Layer("pixelate", "p", self.p.duration)
            layer.mask = np.full((36, 64), 128, np.uint8)
            self.p.layers.append(layer)
            path = os.path.join(d, "a.limproj")
            self.p.save(path)
            q = Project.load(path)
            self.assertEqual(q.timeline.size, (64, 36))
            np.testing.assert_array_equal(q.source.frame(0.5), self.frame(0.5))
            self.assertEqual(q.timeline.to_dict(), self.tl.to_dict())
            np.testing.assert_array_equal(q.layers[0].mask, layer.mask)
            q.resize_canvas(128, 72)
            self.assertEqual(q.layers[0].mask.shape, (72, 128))

    def test_sound_mix_and_export(self):
        with tempfile.TemporaryDirectory() as d:
            song = os.path.join(d, "song.wav")
            write_song(song, 4, ((0, 4),))
            clip, _ = make_clip(song)
            self.assertAlmostEqual(clip.duration, 4, delta=0.01)
            self.add(image_clip(90, duration=1.0), start=0)
            self.tl.place(clip, None, 0)
            clip.duration = 1.0
            self.p.sync_duration()
            full = self.p.sound()
            self.assertEqual(len(full), sound.RATE)
            clip.track(PROP("volume")).value = 50
            self.assertAlmostEqual(np.abs(self.p.sound()).max() / np.abs(full).max(), 0.5, delta=0.01)
            clip.track(PROP("speed")).value = 200
            clip.fade_in = 0.5
            self.assertLess(np.abs(self.p.sound()[:100]).max(), 100)
            effects, _ = discover(EFFECTS_DIR)
            out = exporter.export(self.p.clone(), Renderer(effects), os.path.join(d, "o.mp4"),
                                  "MP4 (H.264)")
            self.assertIn("Audio:", streams(out))
            self.tl.tracks[-1].muted = True
            self.assertIsNone(self.p.sound())
            with self.assertRaises(ValueError):
                video = os.path.join(d, "v.mp4")
                make_video(video)
                self.add(make_clip(video)[0])
                exporter.export(self.p, Renderer(effects), video, "MP4 (H.264)")

    def test_lyrics(self):
        text = "[Chorus]\n<Ana>\nhello my friend\n\n& oh oh\n<Bor> dober dan vsem skupaj\nbye"
        lines = lyrics.parse(text)
        self.assertEqual([x["singer"] for x in lines], ["Ana", "Ana", "Bor", "Bor"])
        self.assertEqual([x["together"] for x in lines], [False, True, False, False])
        plain = lyrics.parse("one two\n& three\nfour")
        self.assertEqual([x["singer"] for x in plain], ["Singer 1", "Singer 2", "Singer 1"])
        times = lyrics.align_linear(lines, 2, 12)
        self.assertEqual(times[0][0], times[1][0])
        self.assertTrue(times[0][0] >= 2 and times[-1][1] <= 12)
        self.assertTrue(times[2][0] < times[3][0])
        with tempfile.TemporaryDirectory() as d:
            song = os.path.join(d, "s.wav")
            write_song(song)
            three = lyrics.parse("la la la la\nla la la la\nla la la la la la")
            times, found = lyrics.align_audio(three, sound.decode(song), sound.RATE, 0, 8)
            self.assertTrue(found)
            np.testing.assert_allclose([a for a, _ in times], [1.0, 3.0, 5.5], atol=0.35)
        stamped = lyrics.parse("[ar:x]\n[00:01.50]one\n[00:04.00]two")
        self.assertEqual(lyrics.timed(stamped, 0, 10)[0][0], 1.5)
        words = [("Hello", 1.0, 1.4), ("my", 1.4, 1.6), ("friend,", 1.6, 2.2), ("bye", 7, 7.5)]
        times, matched = lyrics.align_words(lines, words, 0, 9)
        self.assertEqual((matched, times[0], times[3][0]), (2, (1.0, 2.2), 7))
        track = self.tl.add_track("lyrics")
        made = lyrics.to_track(track, lines, lyrics.align_linear(lines, 0, 10))
        self.assertEqual([s["name"] for s in track.singers], ["Ana", "Bor"])
        self.assertEqual(len(made), 4)
        for lane in (0, 1):
            clips = track.in_lane(lane)
            self.assertTrue(all(a.end <= b.start + 1e-6 for a, b in zip(clips, clips[1:])))


def PROP(pid):
    from rubedo.edit.model import PROPS
    return PROPS[pid]


class Editor(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.png = os.path.join(self.tmp.name, "in.png")
        cv2.imwrite(self.png, picture(640, 360))
        self.w = MainWindow(data_dir=Path(self.tmp.name, "userdata"))
        self.w.resize(1360, 920)
        self.w.show()
        self.w.activateWindow()
        self.w.open_path(self.png)
        self.w.set_mode("edit")
        self.doc, self.ed = self.w.doc, self.w.editor
        self.tl = self.ed.timeline
        settle()

    def tearDown(self):
        self.doc.mark_saved()
        self.w.close()
        self.tmp.cleanup()

    @property
    def timeline(self):
        return self.doc.project.timeline

    def point(self, clip, part=0.5):
        self.tl.repaint()
        row = next(r for r in self.tl.rows() if clip in r[0].clips and r[1] == clip.lane)
        rect = self.tl.clip_rect(clip, row)
        x = {"start": rect.left() + 2, "end": rect.right() - 2}.get(part,
                                                                    rect.left() + rect.width() * 0.5)
        return QPointF(x, rect.center().y()).toPoint()

    def drag(self, a, b):
        QTest.mousePress(self.tl, Qt.LeftButton, pos=a)
        QTest.mouseMove(self.tl, b)
        QTest.mouseRelease(self.tl, Qt.LeftButton, pos=b)
        settle()

    def test_open_modes_and_shortcuts(self):
        clip = self.timeline.clips()[0]
        self.assertEqual((self.timeline.size, self.doc.project.duration), ((640, 360), 5.0))
        self.assertTrue(self.ed.isVisible())
        self.assertTrue(self.w.actions_by_id["split"].isEnabled())
        self.assertFalse(self.w.actions_by_id["effect.pixelate"].isEnabled())
        QTest.mouseClick(self.tl, Qt.LeftButton, pos=self.point(clip))
        self.assertEqual(self.doc.clip_sel, [clip.uid])
        self.doc.set_time(2.0)
        QTest.keyClick(self.tl, Qt.Key_S)
        self.assertEqual(len(self.timeline.clips()), 2)
        QTest.keyClick(self.tl, Qt.Key_J, Qt.ControlModifier)
        settle()
        self.assertEqual(len(self.timeline.clips()), 1)
        QTest.keyClick(self.tl, Qt.Key_Z, Qt.ControlModifier)
        self.assertEqual(len(self.timeline.clips()), 2)
        self.ed.clip_doc.keys = []
        self.doc.clip_sel = [self.timeline.clips()[1].uid]
        self.doc.changed.emit()
        QTest.mouseClick(self.tl, Qt.LeftButton, pos=self.point(self.timeline.clips()[1]))
        QTest.keyClick(self.tl, Qt.Key_Delete)
        self.assertEqual((len(self.timeline.clips()), self.doc.project.duration), (1, 2.0))
        self.w.set_mode("effects")
        self.assertTrue(self.w.actions_by_id["effect.pixelate"].isEnabled())
        self.assertFalse(self.w.actions_by_id["split"].isEnabled())

    def test_drag_and_trim(self):
        clip = self.timeline.clips()[0]
        a = self.point(clip)
        self.drag(a, a + QPointF(160, 0).toPoint())
        clip = self.timeline.clips()[0]
        self.assertAlmostEqual(clip.start, 160 / self.tl.scale, delta=0.05)
        start, end = clip.start, clip.end
        a = self.point(clip, "start")
        self.drag(a, a + QPointF(80, 0).toPoint())
        clip = self.timeline.clips()[0]
        self.assertAlmostEqual(clip.start, start + 80 / self.tl.scale, delta=0.1)
        self.assertAlmostEqual(clip.end, end, delta=0.01)
        a = self.point(clip, "end")
        self.drag(a, a - QPointF(80, 0).toPoint())
        self.assertAlmostEqual(self.timeline.clips()[0].end, end - 80 / self.tl.scale, delta=0.1)
        for _ in range(3):
            self.doc.step_history(-1)
        self.assertEqual((self.timeline.clips()[0].start, self.timeline.clips()[0].duration), (0, 5))

    def test_overlap_is_resolved(self):
        self.ed.add_files([self.png])
        first, second = self.timeline.clips()
        self.assertEqual(second.start, first.end)
        a = self.point(second)
        self.drag(a, a - QPointF(200, 0).toPoint())
        for track in self.timeline.tracks:
            clips = track.in_lane(0)
            # clips may cover one another partly (a transition), never completely or three deep
            self.assertTrue(all(x.start < y.start and x.end < y.end for x, y in zip(clips, clips[1:])))
            self.assertTrue(all(x.end <= z.start + 1e-6 for x, z in zip(clips, clips[2:])))

    def test_clip_properties_and_keyframes(self):
        self.ed.add_text()
        self.ed.add_text()
        texts = [c for c in self.timeline.clips() if c.kind == "text"]
        self.assertEqual(len(texts), 2)
        self.doc.clip_sel = [c.uid for c in texts]
        self.doc.changed.emit()
        settle()
        cd = self.ed.clip_doc
        self.assertEqual([p.id for p in cd.common_params()], list(KIND_PROPS["text"]))
        row = next(r for r in self.ed.panel.rows if r.param.id == "opacity")
        row.editor.setValue(40)
        self.assertEqual([c.value("opacity", 0) for c in texts], [40, 40])
        texts[0].tracks["opacity"].value = 90
        self.doc.changed.emit()
        self.assertTrue(row.editor.mixed)
        self.doc.clip_sel = [texts[0].uid]
        self.doc.changed.emit()
        settle()
        self.ed.panel.text_edit.setPlainText("Zdravo")
        self.assertEqual(texts[0].text, "Zdravo")
        count = len(self.timeline.clips())              # shortcut letters are just text here
        self.ed.panel.text_edit.setFocus()
        QTest.keyClicks(self.ed.panel.text_edit, " st")
        QTest.keyClick(self.ed.panel.text_edit, Qt.Key_Space)
        settle()
        self.assertEqual((len(self.timeline.clips()), self.w.playing), (count, False))
        self.assertIn("st", texts[0].text)
        self.doc.set_time(texts[0].start + 1)
        cd.select_param("x")
        QTest.keyClick(self.tl, Qt.Key_K)
        self.assertAlmostEqual(texts[0].tracks["x"].keys[0].t, 1.0)
        self.doc.set_time(texts[0].start + 2)
        next(r for r in self.ed.panel.rows if r.param.id == "x").editor.setValue(30)
        self.assertEqual(len(texts[0].tracks["x"].keys), 2)
        self.assertTrue(self.ed.keyframes.isVisible())
        self.ed.sheet.repaint()
        self.ed.curve.repaint()
        self.w.select_all_keys()
        self.assertEqual(len(cd.keys), 2)
        keyops.delete(cd)
        self.assertFalse(texts[0].tracks["x"].animated)
        self.doc.step_history(-1)
        self.assertEqual(len(self.timeline.find(texts[0].uid)[1].tracks["x"].keys), 2)

    def test_speed_changes_length(self):
        video = os.path.join(self.tmp.name, "v.mp4")
        make_video(video)
        self.doc.mark_saved()
        self.w.open_path(video)
        clip = self.timeline.clips()[0]
        self.doc.clip_sel = [clip.uid]
        self.doc.changed.emit()
        settle()
        row = next(r for r in self.ed.panel.rows if r.param.id == "speed")
        row.editor.setValue(200)
        self.assertAlmostEqual(clip.duration, 1.0)
        self.assertAlmostEqual(self.doc.project.duration, 1.0)
        self.ed.separate_audio(clip)
        self.assertEqual(sorted(c.kind for c in self.timeline.clips()), ["audio", "video"])
        self.assertEqual(clip.value("volume", 0), 0)
        self.w.toggle_play()
        self.assertTrue(self.w.playing)
        self.assertTrue(os.path.isfile(self.w._sound[1]))
        self.w.stop()

    def test_missing_file_stops_export(self):
        video = os.path.join(self.tmp.name, "gone.mp4")
        make_video(video)
        self.ed.add_files([video])
        clip = next(c for c in self.timeline.clips() if c.kind == "video")
        clip.path += ".moved"
        with self.assertRaises(RuntimeError):
            exporter.export(self.doc.project, Renderer(self.doc.effects),
                            os.path.join(self.tmp.name, "o.mp4"), "MP4 (H.264)", audio=False)

    def test_templates_and_settings(self):
        self.doc.mark_saved()
        dialog = ProjectDialog(self.w, self.w.settings)
        names = [t["name"] for t in dialog.templates]
        self.assertIn("YouTube HD shorts", names)
        dialog.list.setCurrentRow(names.index("YouTube HD shorts"))
        self.assertEqual((dialog.values()["width"], dialog.values()["height"]), (1080, 1920))
        dialog.save_template("Mine")
        self.assertEqual(self.w.settings["templates"][0]["name"], "Mine")
        dialog.delete_template()
        self.assertEqual(self.w.settings["templates"], [])
        self.w.set_project(Project.new(1080, 1920, 30, transitions=self.w.transitions))
        self.ed.add_files([self.png])
        self.assertEqual(self.timeline.size, (1080, 1920))
        self.ed.apply_project_settings({"width": 640, "height": 640, "fps": 24, "background": "#ff0000"})
        self.ed.canvas.repaint()
        self.assertEqual(tuple(self.doc.project.source.frame(1)[2, 2]), (255, 0, 0))

    def test_lyrics_import(self):
        path = os.path.join(self.tmp.name, "song.txt")
        Path(path).write_text("<Ana>\nprva vrstica\n<Bor>\n& druga hkrati\ntretja čaša, že", encoding="cp1250")
        dialog = LyricsDialog(self.w, [], None, False, False)
        dialog.path.setText(path)
        self.assertEqual(len(dialog.lines), 3)
        self.assertIn("čaša, že", dialog.lines[2]["text"])
        self.ed.place_lyrics(dialog.lines, None, "even")
        track = next(t for t in self.timeline.tracks if t.kind == "lyrics")
        self.assertEqual([s["name"] for s in track.singers], ["Ana", "Bor"])
        self.assertEqual(track.clips[0].start, track.clips[1].start)
        settle()
        self.tl.repaint()
        self.ed.panel.rebuild()
        settle()


if __name__ == "__main__":
    unittest.main()
