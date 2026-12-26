"""Keyboard shortcuts: defaults, overridden by hotkeys.json."""
import json
from pathlib import Path

from PySide6.QtGui import QKeySequence

DEFAULTS = {
    "open": "Ctrl+O", "save": "Ctrl+S", "save_as": "Ctrl+Shift+S", "export": "Ctrl+E",
    "quit": "Ctrl+Q",
    "undo": "Ctrl+Z", "redo": ["Ctrl+Y", "Ctrl+Shift+Z"],
    "delete": "Delete",
    "add_keyframe": "K", "delete_keyframes": "", "select_all_keyframes": "Ctrl+A",
    "previous_keyframe": "J", "next_keyframe": "L",
    "both_smooth": "F9", "both_linear": "F10", "both_hold": "F11", "both_free": "F12",
    "left_smooth": "", "left_linear": "", "left_hold": "", "left_free": "",
    "right_smooth": "", "right_linear": "", "right_hold": "", "right_free": "",
    "rename_effect": "F2", "duplicate_effect": "Ctrl+D", "remove_effect": "",
    "move_effect_up": "Ctrl+Up", "move_effect_down": "Ctrl+Down",
    "paint_mask": "B", "eraser": "E", "smaller_brush": "[", "larger_brush": "]",
    "mask_keyframe": "M",
    "fit_view": "Ctrl+0",
    "play": "Space", "previous_frame": ",", "next_frame": ".", "go_to_start": "Home",
    "go_to_end": "End",
    "open_effects_folder": "", "reload_effects": "F5",
    "open_hotkeys_file": "", "reload_hotkeys": "Shift+F5",
}


def load(path):
    """Returns ({action: [keys]}, [warnings]). Missing file or entry means default."""
    keys = {k: _as_list(v) for k, v in DEFAULTS.items()}
    path, warnings, user = Path(path), [], {}
    if path.is_file():
        try:
            user = json.loads(path.read_text(encoding="utf-8-sig"))
            if not isinstance(user, dict):
                raise ValueError("it must contain { \"action\": \"key\" } pairs")
        except (ValueError, OSError) as e:
            return keys, [f"{path.name} could not be read, using defaults: {e}"]
    if "delete" not in user:       # a shortcut file from the previous version
        for old, key in (("delete_keyframes", "Delete"), ("remove_effect", "Shift+Delete")):
            if user.get(old) == key:
                del user[old]
    for action, value in user.items():
        if action.startswith("_"):
            continue
        if action not in DEFAULTS and not action.startswith("effect."):
            warnings.append(f"Unknown action '{action}'")
            continue
        wanted = _as_list(value)
        if all(isinstance(k, str) and _valid(k) for k in wanted):
            keys[action] = wanted
        else:
            warnings.append(f"'{action}': key not understood, using the default")
    used = {}
    for action, sequences in keys.items():
        for k in sequences:
            text = QKeySequence(k).toString()
            if text in used:
                warnings.append(f"'{text}' is set for both '{used[text]}' and '{action}'")
            used[text] = action
    return keys, warnings


def _as_list(value):
    return [k for k in (value if isinstance(value, list) else [value]) if k != ""]


def _valid(text):
    seq = QKeySequence(text)
    return not seq.isEmpty() and all(seq[i].key() != 0x01ffffff for i in range(seq.count())) \
        and seq.toString() != ""
