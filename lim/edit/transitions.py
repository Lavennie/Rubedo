"""Finds transitions: every sub-folder of transitions/ with transition.json and transition.py."""
import importlib.util
import json
import sys
from dataclasses import dataclass
from pathlib import Path

from ..plugins import _make_param

FOLDER = Path(__file__).resolve().parents[2] / "transitions"


@dataclass
class Transition:
    id: str
    name: str
    apply: object
    params: list
    order: int = 100

    def values(self, chosen):
        return {p.id: p.clamp(chosen.get(p.id, p.default)) for p in self.params}


def discover(root=FOLDER):
    found, errors = {}, []
    for folder in sorted(root.iterdir()) if root.is_dir() else []:
        if not (folder / "transition.json").is_file():
            continue
        try:
            meta = json.loads((folder / "transition.json").read_text(encoding="utf-8-sig"))
            name = f"lim_transition_{folder.name}"
            spec = importlib.util.spec_from_file_location(name, folder / "transition.py")
            module = importlib.util.module_from_spec(spec)
            sys.modules[name] = module
            spec.loader.exec_module(module)
            if not callable(getattr(module, "apply", None)):
                raise ValueError("transition.py has no apply() function")
            found[folder.name] = Transition(folder.name, meta.get("name", folder.name), module.apply,
                                            [_make_param(p) for p in meta.get("params", [])],
                                            meta.get("order", 100))
        except Exception as e:
            errors.append(f"transition {folder.name}: {e}")
    ordered = sorted(found.values(), key=lambda t: (t.order, t.name))
    return {t.id: t for t in ordered}, errors
