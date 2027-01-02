import unittest

import numpy as np

from test_app import settle
import test_editor

from rubedo.edit import transitions


class Values(unittest.TestCase):
    setUp, tearDown = test_editor.Editor.setUp, test_editor.Editor.tearDown

    def effect(self, effect_id="pixelate"):
        self.w.set_mode("effects")
        self.w.add_effect(effect_id)
        settle()
        return self.doc.layer, self.doc.effects[effect_id]

    def row(self, pid):
        return next(r for r in self.w.props.rows if getattr(r, "param", None) is not None and r.param.id == pid)

    def stretchy(self):
        """An effect with a number that may be typed past its slider."""
        return next(i for i, e in sorted(self.doc.effects.items()) if any(
            p.type == "float" and p.id not in ("strength", "shape_only") and p.bounds[1] > p.max
            for p in e.params))

    def test_numbers_may_be_typed_past_the_slider_but_not_past_what_works(self):
        layer, effect = self.effect(self.stretchy())
        size = next(p for p in effect.params if p.type == "float" and p.id not in ("strength", "shape_only")
                    and p.bounds[1] > p.max)
        low, high = size.bounds
        self.assertGreater(high, size.max)
        row = self.row(size.id)
        past = round((size.max + size.bounds[1]) / 2, 2)
        row.editor.setValue(past)
        settle()
        self.assertEqual(layer.tracks[size.id].value, past)
        row.editor.setValue(10 ** 9)
        self.assertEqual(row.editor.value(), high)
        row.editor.setValue(-10 ** 9)
        self.assertEqual(row.editor.value(), low)
        self.assertEqual(size.clamp(10 ** 9), high)

    def test_follow_sound_can_drive_another_property(self):
        layer, effect = self.effect()
        layer.track(effect.param("react")).value = 1
        layer.react_to, layer.react_range = "size", [4, 60]
        self.doc.changed.emit()
        settle()
        renderer, project = self.w.canvas.renderer, self.doc.project
        loud = [renderer.render(project, t, (160, 90)).astype(int) for t in np.arange(0, 2, 0.13)]
        self.assertFalse(renderer.errors)
        self.assertGreater(max(np.abs(a - loud[0]).mean() for a in loud), 0.5)       # it moves
        data = project.layers[0].to_dict()
        self.assertEqual((data["react_to"], data["react_range"]), ("size", [4, 60]))
        project.restore(project.snapshot())
        self.assertEqual(project.layers[0].react_to, "size")

    def test_every_new_transition_starts_and_ends_cleanly(self):
        found, errors = transitions.discover()
        self.assertFalse(errors)
        self.assertGreaterEqual(len(found), 50)
        for wanted in ("page_flip", "water_drops", "brush_strokes", "claw_tear"):
            self.assertIn(wanted, found)
        from rubedo.edit import compose
        gpu = compose.gpus.get()
        composer = compose.Composer.__new__(compose.Composer)
        composer.transitions, composer.errors = found, {}
        w, h = 96, 54
        pictures = []
        for seed in (1, 2):
            rgba = np.full((h, w, 4), 255, np.uint8)
            rgba[..., :3] = np.random.default_rng(seed).integers(60, 200, (6, 8, 3)).repeat(9, 0).repeat(12, 1)
            pictures.append(np.ascontiguousarray(rgba))

        def frame(name, t):
            textures = [gpu.filled((w, h), (0, 0, 0, 0)) for _ in pictures]
            for texture, picture in zip(textures, pictures):
                texture.tex.write(picture)
            out = composer.blend(gpu, name, {}, *textures, t, (w, h), name)
            result = gpu.read(out, 4).astype(int)
            gpu.free(out)
            return result
        for name in found:
            with self.subTest(name):
                first, last, middle = frame(name, 0.0), frame(name, 1.0), frame(name, 0.4)
                self.assertLess(np.abs(first - pictures[0]).mean(), 1.0)
                self.assertLess(np.abs(last - pictures[1]).mean(), 1.0)
                self.assertGreater(np.abs(middle - pictures[0]).mean(), 1.0)


if __name__ == "__main__":
    unittest.main()
