"""Finds transitions: every sub-folder of transitions/ with transition.json and
transition.glsl (runs on the graphics card) or transition.py."""
import importlib.util
import json
import sys
from dataclasses import dataclass
from pathlib import Path

from .. import shaders
from ..plugins import _make_param

FOLDER = Path(__file__).resolve().parents[2] / "transitions"


@dataclass
class Transition:
    id: str
    name: str
    apply: object
    params: list
    order: int = 100
    shader: str = ""

    def values(self, chosen):
        return {p.id: p.clamp(chosen.get(p.id, p.default)) for p in self.params}


def discover(root=FOLDER):
    found, errors = {}, []
    for folder in sorted(root.iterdir()) if root.is_dir() else []:
        if not (folder / "transition.json").is_file():
            continue
        try:
            meta = json.loads((folder / "transition.json").read_text(encoding="utf-8-sig"))
            params = [_make_param(p) for p in meta.get("params", [])]
            apply, shader = None, ""
            if (folder / "transition.glsl").is_file():
                shader = shaders.transition_source(
                    params, (folder / "transition.glsl").read_text(encoding="utf-8-sig"))
            else:
                name = f"rubedo_transition_{folder.name}"
                spec = importlib.util.spec_from_file_location(name, folder / "transition.py")
                module = importlib.util.module_from_spec(spec)
                sys.modules[name] = module
                spec.loader.exec_module(module)
                apply = getattr(module, "apply", None)
                if not callable(apply):
                    raise ValueError("transition.py has no apply() function")
            found[folder.name] = Transition(folder.name, meta.get("name", folder.name), apply, params,
                                            meta.get("order", 100), shader)
        except Exception as e:
            errors.append(f"transition {folder.name}: {e}")
    ordered = sorted(found.values(), key=lambda t: (t.order, t.name))
    return {t.id: t for t in ordered}, errors
