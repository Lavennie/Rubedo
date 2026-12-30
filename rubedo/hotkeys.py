"""Keyboard shortcuts: defaults, overridden by hotkeys.json."""
import json
from pathlib import Path

from PySide6.QtGui import QKeySequence

DEFAULTS = {
    "new": "Ctrl+N", "open": "Ctrl+O", "save": "Ctrl+S", "save_as": "Ctrl+Shift+S", "export": "Ctrl+E",
    "quit": "Ctrl+Q",
    "undo": "Ctrl+Z", "redo": ["Ctrl+Y", "Ctrl+Shift+Z"],
    "delete": "Delete", "cut": "Ctrl+X", "copy": "Ctrl+C", "paste": "Ctrl+V",
    "trim_start": "Q", "trim_end": "W", "ripple_delete": "Shift+Delete",
    "nudge_left": "Alt+Left", "nudge_right": "Alt+Right", "mark_in": "I", "mark_out": "O",
    "toggle_handles": "H", "toggle_effect": "V",
    "find_effect": "Ctrl+F", "add_keyframe": "K", "delete_keyframes": "", "select_all_keyframes": "Ctrl+A",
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
    "settings": "Ctrl+,",
    "split": "S", "join": "Ctrl+J", "unjoin": "Ctrl+Shift+J", "add_media": "Ctrl+I", "add_text": "T",
    "import_lyrics": "", "project_settings": "", "edit_mode": "Alt+1", "effects_mode": "Alt+2",
    "zoom_in": "Ctrl+=", "zoom_out": "Ctrl+-", "zoom_fit": "Ctrl+Shift+0",
    "loop_mark": "Ctrl+L", "clear_mark": "Escape", "generate_curve": "Ctrl+G",
}


def resolve(overrides):
    """Returns ({action: [keys]}, [warnings]) for a scheme: Default plus its differences."""
    keys = {k: _as_list(v) for k, v in DEFAULTS.items()}
    warnings = []
    for action, value in overrides.items():
        if action.startswith("_") or action not in DEFAULTS and not action.startswith("effect."):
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


def read_old_file(path):
    """Changes a user made in the hotkeys.json of an earlier version."""
    try:
        user = json.loads(Path(path).read_text(encoding="utf-8-sig"))
        old_defaults = {"delete_keyframes": "Delete", "remove_effect": "Shift+Delete"}
        return {k: v for k, v in user.items()
                if not k.startswith("_") and v != DEFAULTS.get(k, "") and v != old_defaults.get(k)
                and k not in ("open_hotkeys_file", "reload_hotkeys")}
    except (OSError, ValueError, AttributeError):
        return {}


def _as_list(value):
    return [k for k in (value if isinstance(value, list) else [value]) if k != ""]


def _valid(text):
    seq = QKeySequence(text)
    return not seq.isEmpty() and all(seq[i].key() != 0x01ffffff for i in range(seq.count())) \
        and seq.toString() != ""
