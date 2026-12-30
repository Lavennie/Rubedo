"""Painting masks, hiding a parent effect, black holes that act together."""
import unittest

import cv2
import numpy as np

from test_v7 import EFFECTS, make

from rubedo.media import ImageSource
from rubedo.model import Project
from rubedo.render import Renderer


def project_of(*layers, colour=60):
    project = Project()
    project.source = ImageSource(np.full((90, 160, 3), colour, np.uint8))
    project.layers = list(layers)
    return project


class PaintingTest(unittest.TestCase):
    def test_the_picture_follows_every_dab_of_a_stroke(self):
        layer = make("invert")
        project, renderer = project_of(layer), Renderer(EFFECTS)
        live = np.zeros((90, 160), np.uint8)          # one array, changed in place like the brush does
        for size in (None, (80, 45)):
            live[:] = 0
            first = renderer.render(project, 0, size, {layer: live}).astype(int)
            live[:, : live.shape[1] // 2] = 255
            second = renderer.render(project, 0, size, {layer: live}).astype(int)
            live[:, :] = 128
            third = renderer.render(project, 0, size, {layer: live}).astype(int)
            self.assertLess(first.mean(), 62)
            self.assertGreater(second[:, : second.shape[1] // 2 - 2].mean(), 190)
            self.assertLess(second[:, second.shape[1] // 2 + 2:].mean(), 62)
            self.assertAlmostEqual(third.mean(), 60 + (195 - 60) * 128 / 255, delta=2)   # soft, not on/off


class HolesTest(unittest.TestCase):
    def picture(self, *layers):
        renderer = Renderer(EFFECTS)
        project = project_of(*layers)
        image = np.zeros((90, 160, 3), np.uint8)
        image[::6] = 200
        image[:, ::6] = 200
        project.source = ImageSource(image)
        out = renderer.render(project, 1.0).astype(int)
        self.assertFalse(renderer.errors, renderer.errors)
        return out

    def test_two_holes_act_as_one_system(self):
        a, b = make("black_hole", center_x=0.3), make("black_hole", center_x=0.7)
        together = self.picture(a, b)
        a2, b2 = make("black_hole", center_x=0.3, alone=1), make("black_hole", center_x=0.7, alone=1)
        apart = self.picture(a2, b2)
        self.assertGreater(np.abs(together - apart).mean(), 3)
        self.assertLess(np.abs(together - self.picture(b, a)).mean(), 1.5)   # the order hardly matters

    def test_a_switched_off_hole_is_left_out(self):
        a, b = make("black_hole", center_x=0.3), make("black_hole", center_x=0.7, strength=0.0)
        self.assertTrue(np.array_equal(self.picture(a, b), self.picture(a)))
        b.enabled = False
        self.assertTrue(np.array_equal(self.picture(a, b), self.picture(a)))


class PlaybackTest(unittest.TestCase):
    def picture(self, layer, t):
        renderer = Renderer(EFFECTS)
        out = renderer.render(project_of(layer), t).astype(int)
        self.assertFalse(renderer.errors, renderer.errors)
        return out

    def test_a_still_picture_does_not_move(self):
        layer = make("flower_frame", playback=1, grow=2.0)
        self.assertTrue(np.array_equal(self.picture(layer, 0.0), self.picture(layer, 3.3)))

    def test_the_wind_up_can_be_skipped(self):
        playing = make("crack_spread", start=1.0, duration=2.0)
        skipped = make("crack_spread", start=1.0, duration=2.0, playback=2)
        self.assertEqual(np.abs(self.picture(playing, 0.0) - 60).max(), 0)        # not there yet
        self.assertTrue(np.array_equal(self.picture(skipped, 0.0), self.picture(playing, 3.0)))

    def test_every_listed_wind_up_leads_somewhere_visible(self):
        renderer = Renderer(EFFECTS)
        for effect in EFFECTS.values():
            if not effect.intro:
                continue
            layer = make(effect.id, playback=1)
            renderer.render(project_of(layer), 0.0)
            self.assertFalse(renderer.errors, (effect.id, renderer.errors))


class HiddenParentTest(unittest.TestCase):
    def picture(self, *layers):
        renderer = Renderer(EFFECTS)
        out = renderer.render(project_of(*layers), 1.0).astype(int)
        self.assertFalse(renderer.errors, renderer.errors)
        return out

    def test_a_hidden_parent_only_lends_its_shape(self):
        lit = self.picture(make("emotion_symbols", radius=0.25))
        shape = np.abs(lit - 60).max(axis=2) > 40          # clearly changed by the parent
        near = np.abs(lit - 60).max(axis=2) > 3
        kept = cv2.dilate(near.astype(np.uint8), np.ones((13, 13), np.uint8)) == 0      # well away from it
        parent, child = make("emotion_symbols", radius=0.25), make("invert")
        parent.track(EFFECTS["emotion_symbols"].param("shape_only")).value = 1.0
        child.targets = [parent.uid]
        inside = self.picture(parent, child)
        child.how = 2
        outside = self.picture(parent, child)
        self.assertTrue(shape.any() and kept.any())
        self.assertLessEqual(np.abs(inside[shape] - 195).max(), 3)      # the child alone, no spotlight
        self.assertLessEqual(np.abs(outside[shape] - 60).max(), 3)
        self.assertLessEqual(np.abs(outside[kept] - 195).max(), 3)

    def test_a_hidden_effect_without_children_draws_nothing_and_is_saved(self):
        parent = make("emotion_symbols")
        parent.track(EFFECTS["emotion_symbols"].param("shape_only")).value = 1.0
        self.assertEqual(np.abs(self.picture(parent) - 60).max(), 0)
        old = parent.to_dict()
        old["tracks"], old["hidden"] = {}, True
        self.assertEqual(type(parent).from_dict(old).tracks["shape_only"].value, 1.0)

    def test_the_slider_fades_between_shown_and_shape_only(self):
        parent, child = make("emotion_symbols", radius=0.25), make("invert")
        child.targets = [parent.uid]
        track = parent.track(EFFECTS["emotion_symbols"].param("shape_only"))
        shown = self.picture(parent, child)
        track.value = 1.0
        shape = self.picture(parent, child)
        track.value = 0.5
        half = self.picture(parent, child)
        self.assertGreater(np.abs(shown - shape).max(), 40)
        self.assertLessEqual(np.abs(half - (shown + shape) / 2).max(), 2)


if __name__ == "__main__":
    unittest.main()
