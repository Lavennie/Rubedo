"""User settings, kept in userdata/ next to the app (never overwritten by updates)."""
import copy
import json
import os
from pathlib import Path

DEFAULTS = {
    "text_size": 10,
    "theme": "Dark",
    "extra_effects": "",           # more effects, from a folder outside the app
    "extra_themes": "",            # the same for colour themes; new themes are saved there
    "handle_opacity": 55,          # percent: handles and the mask tint over the picture
    "hotkey_scheme": "Default",
    "hotkey_schemes": {},          # name -> {action: key}, only differences from Default
    "favorites": [
        {"group": "", "effects": ["color_shift", "water_ripple", "pixelate"]},
        {"group": "Light", "effects": ["glow", "vignette", "light_leak", "light_sweep"]},
        {"group": "Retro", "effects": ["glitch", "vhs", "film_grain", "scanlines"]},
        {"group": "Weather", "effects": ["snow", "rain", "fog", "fireflies"]},
    ],
    "templates": [],
    "colors": [],                  # [{"name", "color": "#rrggbb"}] saved in any colour picker
}


class Settings:
    def __init__(self, folder):
        self.folder = Path(folder)
        self.file = self.folder / "settings.json"
        self.data = copy.deepcopy(DEFAULTS)
        self.warning = ""
        try:
            if self.file.is_file():
                user = json.loads(self.file.read_text(encoding="utf-8-sig"))
                for key, value in user.items():
                    if key in DEFAULTS and isinstance(value, type(DEFAULTS[key])):
                        self.data[key] = value
        except (ValueError, OSError) as e:
            self.warning = f"settings.json could not be read, using defaults: {e}"

    def __getitem__(self, key):
        return self.data[key]

    def __setitem__(self, key, value):
        self.data[key] = value

    def save(self):
        self.folder.mkdir(parents=True, exist_ok=True)
        tmp = self.file.with_suffix(".tmp")
        tmp.write_text(json.dumps(self.data, indent=1), encoding="utf-8")
        os.replace(tmp, self.file)
