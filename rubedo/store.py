"""User settings, kept in userdata/ next to the app (never overwritten by updates)."""
import copy
import json
import os
from pathlib import Path

DEFAULTS = {
    "text_size": 11,
    "theme": "Dark",
    "extra_effects": "",           # more effects, from a folder outside the app
    "extra_themes": "",            # the same for colour themes; new themes are saved there
    "handle_opacity": 55,          # percent: handles and the mask tint over the picture
    "hotkey_scheme": "Default",
    "hotkey_schemes": {},          # name -> {action: key}, only differences from Default
    "favorites": [
        {"group": "", "effects": ["color_shift", "camera"]},
        {"group": "Light", "effects": ["glow", "god_rays", "light_leak", "lens_flare", "vignette"]},
        {"group": "Elements", "effects": ["fire", "water", "lightning", "wind", "rain", "snow"]},
        {"group": "Characters", "effects": ["chibi_animals", "monsters", "slime_buddy", "cute_shapes",
                                             "emotion_symbols"]},
        {"group": "Art", "effects": ["art_worlds", "watercolor", "oil_paint", "pencil_sketch", "comic"]},
    ],
    "templates": [],
    "last_folders": {},            # "open", "save", "export" -> the folder used last
    "recent": [],                  # files opened or saved, newest first
    "recent_count": 10,            # how many of them File > Open recent offers (0: none)
    "version": 2,
    "colors": [],                  # [{"name", "color": "#rrggbb"}] saved in any colour picker
}


# what version 1 came with: settings still equal to these follow the new defaults
OLD_TEXT_SIZE = 10
OLD_FAVORITES = [
    {"group": "", "effects": ["color_shift", "water_ripple", "pixelate"]},
    {"group": "Light", "effects": ["glow", "vignette", "light_leak", "light_sweep"]},
    {"group": "Retro", "effects": ["glitch", "vhs", "film_grain", "scanlines"]},
    {"group": "Weather", "effects": ["snow", "rain", "fog", "fireflies"]},
]
RECENT_MAX = 30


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
                if user.get("version", 1) < 2:
                    if self.data["text_size"] == OLD_TEXT_SIZE:
                        self.data["text_size"] = DEFAULTS["text_size"]
                    if self.data["favorites"] == OLD_FAVORITES:
                        self.data["favorites"] = copy.deepcopy(DEFAULTS["favorites"])
                    self.data["version"] = 2
        except (ValueError, OSError) as e:
            self.warning = f"settings.json could not be read, using defaults: {e}"

    def __getitem__(self, key):
        return self.data[key]

    def __setitem__(self, key, value):
        self.data[key] = value

    def folder_for(self, kind, name=""):
        """Where a file dialog of this kind should start: the folder used last, plus a file name."""
        folder = self.data["last_folders"].get(kind, "")
        if not (isinstance(folder, str) and folder and os.path.isdir(folder)):
            return name
        return os.path.join(folder, name) if name else folder

    def used(self, kind, path):
        """Remembers the folder of a file just opened, saved or exported."""
        self.data["last_folders"][kind] = str(Path(path).resolve().parent)
        self._save_quietly()

    def add_recent(self, path):
        path = str(Path(path).resolve())
        same = os.path.normcase(path)
        others = [p for p in self.data["recent"] if isinstance(p, str) and os.path.normcase(p) != same]
        self.data["recent"] = [path, *others][:RECENT_MAX]
        self._save_quietly()

    def recent(self):
        return [p for p in self.data["recent"] if isinstance(p, str)][:max(0, self.data["recent_count"])]

    def _save_quietly(self):
        try:
            self.save()
        except OSError:          # a read-only folder must not stop opening or saving work
            pass

    def save(self):
        self.folder.mkdir(parents=True, exist_ok=True)
        tmp = self.file.with_suffix(".tmp")
        tmp.write_text(json.dumps(self.data, indent=1), encoding="utf-8")
        os.replace(tmp, self.file)
