"""A project that shows one picture for its whole length, for tests."""
from rubedo.edit.model import Clip, Timeline
from rubedo.model import Project


def still(image):
    project = Project()
    project.set_timeline(Timeline(image.shape[1], image.shape[0]))
    project.timeline.place(Clip("image", duration=project.duration, name="Picture", image=image), start=0.0)
    return project
