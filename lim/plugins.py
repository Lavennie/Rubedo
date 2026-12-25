"""Finds effects: every sub-folder of effects/ with effect.json and effect.py."""
import importlib.util
import json
import sys
from dataclasses import dataclass, field
from pathlib import Path


@dataclass
class Param:
    id: str
    label: str
    type: str = "float"      # float, int, bool, choice
    default: float = 0.0
    min: float = 0.0
    max: float = 1.0
    step: float = 0.01
    options: list = field(default_factory=list)

    def clamp(self, v):
        v = max(self.min, min(self.max, v))
        return v if self.type == "float" else int(round(v))


STRENGTH = Param("strength", "Strength", default=1.0)


@dataclass
class Effect:
    id: str
    name: str
    apply: object
    params: list
    category: str = "Effects"
    description: str = ""
    icon: str = ""
    toolbar: bool = True
    order: int = 100

    def param(self, pid):
        return next((p for p in self.params if p.id == pid), None)


def _make_param(d):
    p = Param(**d)
    if p.type not in ("float", "int", "bool", "choice"):
        raise ValueError(f"unknown parameter type '{p.type}'")
    if p.type == "bool":
        p.min, p.max, p.step = 0, 1, 1
    if p.type == "choice":
        if not p.options:
            raise ValueError(f"'{p.id}' needs options")
        p.min, p.max, p.step = 0, len(p.options) - 1, 1
    if p.id == "strength" or p.min > p.max:
        raise ValueError(f"bad parameter '{p.id}'")
    p.default = p.clamp(p.default)
    return p


def load_effect(folder: Path):
    meta = json.loads((folder / "effect.json").read_text(encoding="utf-8-sig"))
    name = f"lim_effect_{folder.name}"
    spec = importlib.util.spec_from_file_location(name, folder / "effect.py")
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    if not callable(getattr(module, "apply", None)):
        raise ValueError("effect.py has no apply() function")
    params = [STRENGTH] + [_make_param(p) for p in meta.get("params", [])]
    if len({p.id for p in params}) != len(params):
        raise ValueError("two parameters share the same id")
    icon = meta.get("icon", "")
    if icon and (folder / icon).is_file():
        icon = str(folder / icon)
    return Effect(folder.name, meta.get("name", folder.name), module.apply, params,
                  meta.get("category", "Effects"), meta.get("description", ""), icon,
                  meta.get("toolbar", True), meta.get("order", 100))


def discover(root: Path):
    """Returns ({id: Effect}, [error messages]). A broken effect never stops the app."""
    effects, errors = {}, []
    for folder in sorted(root.iterdir()) if root.is_dir() else []:
        if not (folder / "effect.json").is_file():
            continue
        try:
            effects[folder.name] = load_effect(folder)
        except Exception as e:
            errors.append(f"{folder.name}: {e}")
    ordered = sorted(effects.values(), key=lambda e: (e.order, e.name))
    return {e.id: e for e in ordered}, errors
