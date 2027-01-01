"""The layout of everything Rubedo saves, so that each later version still opens it.

Promise: whatever v1.0.0 or later saved can be opened by every later version.

When a saved layout changes (a key renamed, moved or given another meaning):
  1. raise the number below,
  2. add a function to UPGRADES that turns the previous layout into the new one,
  3. never remove an old function.
Only adding a key that has a sensible default needs none of this, as long as loading uses that default.
The samples in tests/data/v1.0.0 check the promise; never regenerate them."""

PROJECT = 2          # project.json inside a .rubedo file (2: keyframed liquify)
SETTINGS = 1         # userdata/settings.json
THEME = 1            # userdata/themes/*.json

LATEST = {"project": PROJECT, "settings": SETTINGS, "theme": THEME}
# {kind: {from_number: function(data) -> data}}
UPGRADES = {"project": {1: lambda data: data},        # 2 only added things
            "settings": {}, "theme": {}}


def number(data):
    value = data.get("format", 1)
    return value if isinstance(value, int) else 1


def upgrade(kind, data):
    """(data in today's layout, whether it was saved by a newer version than this one)."""
    have = number(data)
    if have > LATEST[kind]:
        return data, True
    for step in range(have, LATEST[kind]):
        data = UPGRADES[kind][step](data)
    return data, False
