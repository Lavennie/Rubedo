"""Right-hand panel: video settings, properties, timing/loops and mask."""
import numpy as np
from PySide6.QtCore import Qt, QSignalBlocker, QTimer, QObject, QEvent
from PySide6.QtGui import QPainter
from PySide6.QtWidgets import (QWidget, QVBoxLayout, QHBoxLayout, QGridLayout, QLabel, QSlider,
                               QCheckBox, QComboBox, QPushButton, QToolButton, QScrollArea,
                               QGroupBox, QFormLayout, QApplication, QAbstractSpinBox,
                               QAbstractSlider, QScrollBar)

from .. import themes
from ..curves import add_range, set_range
from ..model import APPLY_HOW, reaches
from ..render import sound_range
from . import keyops
from .color_picker import ColorButton
from .document import MASK
from .handles import WARP_TOOLS
from .widgets import ScrubLabel, spin, scrub_for, WheelCombo


class Group(QGroupBox):
    """A titled section. Unless asked to, clicks in its gaps do not count as "empty space"."""

    def __init__(self, title, kind, pass_clicks=False):
        super().__init__(title.replace("&", "&&"))       # a lone & would be read as a shortcut
        self.setObjectName(kind)
        self.pass_clicks = pass_clicks

    def mousePressEvent(self, e):
        super().mousePressEvent(e)
        if not self.pass_clicks:
            e.accept()


class Body(QWidget):
    def __init__(self, doc):
        super().__init__()
        self.doc = doc

    def mousePressEvent(self, e):
        if e.button() == Qt.LeftButton:
            self.doc.clear_params()

    def paintEvent(self, _):
        p = QPainter(self)
        themes.paint_background(p, self.rect(), "properties")


class WheelGuard(QObject):
    """The wheel scrolls the panel everywhere except over a number box. After scrolling, boxes
    that slide under the resting mouse ignore the wheel until the mouse has moved."""

    def __init__(self, panel):
        super().__init__(panel)
        self.panel = panel
        self.anchor = None          # where the mouse was while scrolling
        QApplication.instance().installEventFilter(self)

    def eventFilter(self, obj, event):
        kind = event.type()
        if kind == QEvent.MouseButtonPress:
            self.anchor = None
            return False
        if kind not in (QEvent.Wheel, QEvent.MouseMove) or not isinstance(obj, QWidget):
            return False
        if self.anchor is not None:
            if (event.globalPosition() - self.anchor).manhattanLength() > 6:
                self.anchor = None
        if kind != QEvent.Wheel or not self.panel.isAncestorOf(obj):
            return False
        widget = obj
        while widget is not None and widget is not self.panel:
            if isinstance(widget, QScrollBar):
                break
            if isinstance(widget, WheelCombo) and self.anchor is None \
                    and widget.in_wheel_zone(widget.mapFromGlobal(event.globalPosition()).x()):
                return False                      # the marked end steps through the choices
            if isinstance(widget, (QAbstractSpinBox, QAbstractSlider, QComboBox)):
                # sliders and drop-down lists never take the wheel
                if isinstance(widget, QAbstractSpinBox) and self.anchor is None:
                    return False                  # deliberate: let the field have it
                QApplication.sendEvent(self.panel.verticalScrollBar(), event)
                return True
            widget = widget.parentWidget()
        self.anchor = event.globalPosition()
        return False


def reset_button(action):
    button = QToolButton()
    button.setText("↺")
    button.setObjectName("reset")
    button.setToolTip("Back to the default value")
    button.clicked.connect(lambda _=False: action())
    return button


def with_reset(widget, action):
    """(holder, button): a field with its reset button beside it."""
    holder = QWidget()
    row = QHBoxLayout(holder)
    row.setContentsMargins(0, 0, 0, 0)
    row.addWidget(widget, 1)
    button = reset_button(action)
    row.addWidget(button)
    return holder, button


TOOL_DEFAULTS = {"node_radius": 0.12, "node_strength": 1.0, "warp_radius": 0.12, "warp_strength": 1.0}


class SoundTarget:
    """Under "Follows sound": which property it drives, and between which values."""

    def __init__(self, doc, grid, row):
        self.doc = doc
        self.box = QWidget()
        form = QFormLayout(self.box)
        form.setContentsMargins(0, 0, 0, 0)
        self.drives = WheelCombo()
        self.drives.addItem("Strength", "")
        for param in doc.common_params():
            if param.type in ("float", "int") and param.id not in ("strength", "shape_only"):
                self.drives.addItem(param.label, param.id)
        self.drives.setPlaceholderText("multiple values")
        self.drives.setMaxVisibleItems(20)
        self.low, self.high = spin(0, 1, 0, 0.05), spin(0, 1, 1, 0.05)
        form.addRow("Drives", self.drives)
        form.addRow("When quiet", self.low)
        form.addRow("When loud", self.high)
        grid.addWidget(self.box, row, 0, 1, 3)
        self.drives.currentIndexChanged.connect(self.choose)
        self.low.valueChanged.connect(lambda v: self.set_end(0, v))
        self.high.valueChanged.connect(lambda v: self.set_end(1, v))

    def param(self, layer):
        effect = self.doc.effects[layer.effect_id]
        return effect.param(layer.react_to or "strength") or effect.param("strength")

    def choose(self, index):
        if index < 0:
            return
        for layer in self.doc.layers:
            layer.react_to, layer.react_range = self.drives.itemData(index), None
        self.done(None)

    def set_end(self, end, value):
        for layer in self.doc.layers:
            param = self.param(layer)
            ends = list(sound_range(layer, param))
            ends[end] = param.clamp(value)
            layer.react_range = ends
        self.done(("sound-range", end))

    def done(self, merge):
        self.doc.changed.emit()
        self.doc.commit(merge)

    def refresh(self):
        layer = self.doc.layer
        following = any(l.value(self.doc.effects[l.effect_id].param("react"), self.doc.time)
                        for l in self.doc.layers)
        self.box.setVisible(following)
        if not following:
            return
        targets = {l.react_to for l in self.doc.layers}
        with QSignalBlocker(self.drives):
            self.drives.setCurrentIndex(self.drives.findData(layer.react_to) if len(targets) == 1 else -1)
        param = self.param(layer)
        for end, widget in enumerate((self.low, self.high)):
            with QSignalBlocker(widget):
                widget.setDecimals(0 if param.type == "int" else 2)
                widget.setRange(*param.bounds)
                widget.setSingleStep(param.step or 0.05)
                widget.setValue(sound_range(layer, param)[end])


class ParamRow:
    """Draggable name, slider, number box, reset and keyframe buttons for one property."""
    TICKS = 1000

    def __init__(self, doc, param, grid, row, canvas=None):
        self.doc, self.param, self.canvas = doc, param, canvas
        if param.painted:
            self.painted_row(grid, row)
            return
        self.label = ScrubLabel(param.label)
        self.label.clicked.connect(lambda mods: doc.select_param(
            param.id, bool(mods & Qt.ShiftModifier), bool(mods & Qt.ControlModifier)))
        self.label.started.connect(self.drag_start)
        self.label.moved.connect(self.drag)
        self.label.finished.connect(doc.end_interaction)
        self.key = QToolButton()
        self.key.setToolTip("Add / remove a keyframe at the playhead")
        self.key.clicked.connect(self.toggle_key)
        name = QHBoxLayout()
        icon = themes.icon_pixmap("property_icon", 16)
        if not icon.isNull():
            mark = QLabel()
            mark.setPixmap(icon)
            name.addWidget(mark)
        name.addWidget(self.label, 1)
        grid.addLayout(name, row, 0, 1, 2)
        self.reset = reset_button(self.to_default)
        buttons = QHBoxLayout()
        buttons.addWidget(self.reset)
        buttons.addWidget(self.key)
        grid.addLayout(buttons, row, 2, Qt.AlignRight)
        self.slider = None
        self.before = None
        if param.type == "color":
            self.editor = ColorButton()
            self.editor.started.connect(self.color_started)
            self.editor.previewed.connect(self.edit)
            self.editor.cancelled.connect(lambda _: self.color_finished(None))
            self.editor.picked.connect(self.color_finished)
        elif param.type == "bool":
            self.editor = QCheckBox("On")
            self.editor.clicked.connect(lambda _: self.edit(int(self.editor.checkState() != Qt.Unchecked)))
        elif param.type == "choice":
            self.editor = WheelCombo()
            for i in param.display_order():
                self.editor.addItem(param.options[i], i)
            self.editor.setMaxVisibleItems(20)
            self.editor.setPlaceholderText("multiple values")
            self.editor.currentIndexChanged.connect(lambda row: row >= 0 and self.edit(self.editor.itemData(row)))
        else:
            self.editor = spin(*param.bounds, param.default, param.step,
                               0 if param.type == "int" else 2)
            self.editor.valueChanged.connect(self.edit)
            self.slider = QSlider(Qt.Horizontal)
            self.slider.setRange(0, self.TICKS)
            self.slider.valueChanged.connect(self.slid)
            self.slider.sliderPressed.connect(lambda: setattr(doc, "interacting", True))
            self.slider.sliderReleased.connect(doc.end_interaction)
        if self.slider:
            grid.addWidget(self.slider, row + 1, 0)
            grid.addWidget(self.editor, row + 1, 1, 1, 2)
        else:
            grid.addWidget(self.editor, row + 1, 0, 1, 3)

    def targets(self):
        return self.doc.pairs([self.param])

    # -- colours: the picker previews live, and Cancel puts everything back ----
    def color_started(self):
        self.doc.focus_param(self.param.id)
        tracks = [l.track(p) for l, p in self.targets()]
        tracks += [l.track(self.doc.effects[l.effect_id].param(pid))          # Cancel restores these too
                   for l, p in self.targets() for pid in p.needs]
        self.before = [(t, t.value, [(k, k.v) for k in t.keys]) for t in tracks]
        self.doc.interacting = True

    def color_finished(self, value):
        if self.before is not None:
            for track, fixed, keys in self.before:
                track.value = fixed
                track.keys[:] = [k for k, _ in keys]
                for k, v in keys:
                    k.v = v
            self.before = None
            self.doc.interacting = False
        if value is None:
            self.doc.changed.emit()
        else:
            self.edit(value)

    # -- painted properties: tools for working on the picture -----------------------
    def painted_row(self, grid, row):
        overlay = self.canvas.overlay
        box = QWidget()
        form = QFormLayout(box)
        form.setContentsMargins(0, 0, 0, 0)
        self.info = QLabel()
        self.info.setWordWrap(True)
        form.addRow(self.info)

        def tool(label, lo, hi, step, attr):
            widget = spin(lo, hi, getattr(overlay, attr), step, 2)
            widget.valueChanged.connect(lambda v: (setattr(overlay, attr, v), self.canvas.update()))
            default = TOOL_DEFAULTS[attr]
            form.addRow(label, with_reset(widget, lambda: widget.setValue(default))[0])
            self.tools.append((widget, attr))

        self.tools = []
        if self.param.type == "field":
            tool("Dot size", 0.02, 1.0, 0.02, "node_radius")
            tool("Dot strength", 0.05, 1.0, 0.05, "node_strength")
        else:
            combo = WheelCombo()
            for value, name in WARP_TOOLS:
                combo.addItem(name, value)
            combo.setCurrentIndex(combo.findData(overlay.warp_tool))
            combo.currentIndexChanged.connect(lambda _: setattr(overlay, "warp_tool", combo.currentData()))
            form.addRow("Tool", combo)
            tool("Brush size", 0.02, 0.6, 0.02, "warp_radius")
            tool("Brush strength", 0.05, 1.5, 0.05, "warp_strength")
        buttons = QHBoxLayout()
        self.remove_last = QPushButton("Remove last")
        self.clear = QPushButton("Clear")
        self.remove_last.clicked.connect(lambda _=False: self.trim(-1))
        self.clear.clicked.connect(lambda _=False: self.trim(0))
        buttons.addWidget(self.remove_last)
        buttons.addWidget(self.clear)
        form.addRow(buttons)
        self.combos = {}
        if self.param.type == "warp":
            self.animate_rows(form)
        grid.addWidget(QLabel(f"<b>{self.param.label}</b>"), row, 0, 1, 3)
        grid.addWidget(box, row + 1, 0, 1, 3)

    def animate_rows(self, form):
        """Keyframes for liquify, with the same choices as for the mask."""
        add = QPushButton("Add liquify keyframe at playhead")
        add.setToolTip("Once there is a keyframe, painting at another time adds the next one.")
        add.clicked.connect(self.add_paint_key)
        form.addRow(add)
        self.animation = QLabel()
        form.addRow(self.animation)
        for attr, title, choices in keyops.MASK_OPTIONS:
            combo = WheelCombo()
            combo.setPlaceholderText("multiple values")
            for value, name in choices:
                combo.addItem(name, value)
            combo.setToolTip("Applies to the selected liquify keyframes, or else to the one at or "
                             "before the playhead. It describes the way to the next keyframe.")
            combo.currentIndexChanged.connect(
                lambda _, a=attr, c=combo: keyops.set_mask_option(self.doc, a, c.currentData(),
                                                                  self.option_keys()))
            self.combos[attr] = combo
            form.addRow(title, combo)

    def add_paint_key(self):
        doc = self.doc
        new = [(layer, param.id, layer.set_paint_key(param, doc.key_time(layer, param.id), doc.time,
                                                     doc.tol, doc.aspect))
               for layer, param in self.targets()]
        if new:
            doc.keys = new
            doc.changed.emit()
            doc.commit()

    def option_keys(self):
        chosen = [k for _, pid, k in self.doc.keys if pid == self.param.id]
        if chosen:
            return chosen
        found = []
        for layer, param in self.targets():
            keys = layer.track(param).keys
            t = self.doc.key_time(layer, param.id)
            before = [k for k in keys if k.t <= t + self.doc.tol]
            found += before[-1:] or keys[:1]
        return found

    def trim(self, end):
        """Removes the last stroke (end=-1) or all of them (end=0)."""
        doc = self.doc
        for layer, param in self.targets():
            track = layer.track(param)
            if not track.keys:
                track.value = list(track.value[:end]) if end else []
                if not end:
                    track.base = None
                continue
            key = layer.set_paint_key(param, doc.key_time(layer, param.id), doc.time, doc.tol, doc.aspect)
            key.v = list(key.v[:end]) if end else []
            if not end:
                key.base = None
        doc.changed.emit()
        doc.commit()

    def refresh_painted(self):
        track = self.doc.layer.track(self.doc.effect.param(self.param.id))
        items, base = track.value, track.base
        if track.keys:                  # the keyframe under the playhead, if there is one
            key = track.key_at(self.doc.key_time(self.doc.layer, self.param.id), self.doc.tol)
            items, base = (key.v, key.base) if key else ([], None)
        if self.param.type == "warp":
            self.animation.setText(f"Animated: {len(track.keys)} keyframe(s)" if track.keys else "Not animated")
            targets = self.option_keys()
            for attr, combo in self.combos.items():
                combo.setEnabled(bool(targets))
                if targets:
                    found = {getattr(k, attr) for k in targets}
                    with QSignalBlocker(combo):
                        combo.setCurrentIndex(-1 if len(found) > 1 else combo.findData(found.pop()))
        if self.param.type == "field":
            self.info.setText(f"{len(items)} dot(s). Click or drag on the picture." if items
                              else "Nothing placed: applies everywhere. Click or drag on the picture.")
        else:
            text = (f"{len(items)} brush stamp(s). Drag on the picture." if items
                    else "Drag on the picture to liquify.")
            if track.keys and not track.key_at(self.doc.key_time(self.doc.layer, self.param.id), self.doc.tol):
                text = "Between keyframes: painting here adds one."
            self.info.setText(text)
        self.clear.setEnabled(bool(items) or base is not None or bool(track.keys))
        self.remove_last.setEnabled(bool(items))
        for widget, attr in self.tools:
            with QSignalBlocker(widget):
                widget.setValue(getattr(self.canvas.overlay, attr))

    def slid(self, tick):
        p = self.param
        self.edit(p.min + (p.max - p.min) * tick / self.TICKS)

    def chosen_keys(self):
        return [(l, k) for l, pid, k in self.doc.keys if pid == self.param.id]

    def edit(self, value):
        """Sets this property on the selected keyframes, or on every selected effect."""
        self.doc.focus_param(self.param.id)
        chosen = self.chosen_keys()
        if len(chosen) > 1:
            for layer, key in chosen:
                param = self.doc.effects[layer.effect_id].param(self.param.id)
                key.v = param.clamp(value)
                self.apply_needs(layer, param)
        else:
            for layer, param in self.targets():
                self.doc.set_value(layer, param, value)
                self.apply_set(layer, param, value)
                self.apply_needs(layer, param)
        self.doc.changed.emit()
        self.doc.commit(("value", tuple(self.doc.selected), self.param.id))

    def to_default(self):
        """The property (or its selected keyframes) goes back to the value it started with."""
        self.doc.focus_param(self.param.id)
        chosen = self.chosen_keys()
        if len(chosen) > 1:
            for layer, key in chosen:
                key.v = self.doc.effects[layer.effect_id].param(self.param.id).default
        else:
            for layer, param in self.targets():
                self.doc.set_value(layer, param, param.default)
                self.apply_set(layer, param, param.default)
        self.doc.changed.emit()
        self.doc.commit()

    def apply_needs(self, layer, param):
        """A picked color should show: switches the Color choice to Custom, and the like."""
        effect = self.doc.effects[layer.effect_id]
        for pid, rule in param.needs.items():
            other = effect.param(pid)
            current = layer.value(other, self.doc.time)
            if isinstance(rule, list):
                if int(current) not in rule:
                    self.doc.set_value(layer, other, rule[0])
            elif abs(current - rule["instead_of"]) < 1e-6:
                self.doc.set_value(layer, other, rule["set"])

    def apply_set(self, layer, param, value):
        """Some choices bring other settings with them (a kind of flower and its colours)."""
        index = int(value)
        if not 0 <= index < len(param.sets):
            return
        effect = self.doc.effects[layer.effect_id]
        for pid, other in param.sets[index].items():
            self.doc.set_value(layer, effect.param(pid), other)

    def drag_start(self):
        doc = self.doc
        doc.focus_param(self.param.id)
        self.start = [(l, p, l.value(p, doc.time)) for l, p in doc.pairs()
                      if p.type in ("float", "int")]
        doc.interacting = True

    def drag(self, dx):
        """Moves every selected property by the same share of its range."""
        for layer, param, v0 in self.start:
            self.doc.set_value(layer, param, v0 + dx / 300 * (param.max - param.min))
        self.doc.changed.emit()

    def toggle_key(self):
        doc = self.doc
        doc.focus_param(self.param.id)
        here = [(l, p, l.track(p).key_at(doc.key_time(l, p.id), doc.tol)) for l, p in doc.pairs()]
        clicked = [k for l, p, k in here if p.id == self.param.id]
        if all(clicked):
            doc.keys = [(l, p.id, k) for l, p, k in here if k]
            keyops.delete(doc)
        else:
            keyops.add_at_playhead(doc)

    def refresh(self):
        doc = self.doc
        targets = self.targets()
        if self.param.painted:
            if doc.layer:
                self.refresh_painted()
            return
        if not targets:
            return
        values = [l.value(p, doc.time) for l, p in targets]
        v = doc.layer.value(doc.effect.param(self.param.id), doc.time)
        keys = self.chosen_keys()
        if len(keys) > 1:
            values = [k.v for _, k in keys]
            v = doc.effect.param(self.param.id).clamp(values[0])
        mixed = max(values) - min(values) > 1e-6
        defaults = ([self.doc.effects[l.effect_id].param(self.param.id).default for l, _ in keys]
                    if len(keys) > 1 else [p.default for _, p in targets])
        self.reset.setEnabled(any(abs(a - b) > 1e-6 for a, b in zip(values, defaults)))
        with QSignalBlocker(self.editor):
            if self.param.type == "color":
                if self.before is None:
                    self.editor.set_value(v, mixed)
            elif self.param.type == "bool":
                self.editor.setTristate(mixed)
                self.editor.setCheckState(Qt.PartiallyChecked if mixed else
                                          Qt.Checked if v else Qt.Unchecked)
                self.editor.setText("multiple values" if mixed else "On")
            elif self.param.type == "choice":
                self.editor.setCurrentIndex(-1 if mixed else self.editor.findData(int(v)))
            else:
                self.editor.setValue(v)
                self.editor.set_mixed(mixed)
        if self.slider and not self.slider.isSliderDown():
            with QSignalBlocker(self.slider):
                width = self.param.max - self.param.min
                self.slider.setValue(round((v - self.param.min) / width * self.TICKS) if width else 0)
        chosen = self.param.id in [p.id for p in doc.params()]
        self.label.setStyleSheet(f"font-weight: bold; color: {themes.c('accent').lighter(125).name()};"
                                 if chosen else "")
        keys = [l.track(p).key_at(doc.key_time(l, p.id), doc.tol) for l, p in targets]
        self.key.setText("◆" if all(keys) else "◇")
        animated = any(l.track(p).animated for l, p in targets)
        self.key.setStyleSheet(f"color: {themes.c('keyframe').name()};" if animated else "")


class TargetEditor(Group):
    """What the selected effects are applied to: the picture, or some of the other effects."""

    def __init__(self, doc):
        super().__init__("Applies to", "targets")
        layout = QVBoxLayout(self)
        layers, chosen = doc.project.layers, doc.layers
        allowed = [l for l in layers if l not in chosen
                   and not any(reaches(layers, l, mine) for mine in chosen)]
        self.picture = QCheckBox("The whole picture")
        self.picture.setChecked(not any(l.targets for l in chosen))
        self.picture.clicked.connect(lambda _=False: self.choose(doc, None))
        layout.addWidget(self.picture)
        self.boxes = []
        for other in allowed:
            box = QCheckBox(other.name.replace("&", "&&"))
            box.setChecked(all(other.uid in l.targets for l in chosen))
            box.clicked.connect(lambda on, uid=other.uid: self.choose(doc, uid, on))
            layout.addWidget(box)
            self.boxes.append(box)
        self.how = WheelCombo()
        self.how.addItems(APPLY_HOW)
        self.how.setCurrentIndex(chosen[0].how)
        self.how.setEnabled(any(l.targets for l in chosen))
        self.how.setToolTip("Change what it added: moves, recolors or blurs only what that effect drew.\n"
                            "Only inside its shape: this effect shows where that one is.\n"
                            "Everywhere except it: the other way round.")
        self.how.activated.connect(lambda i: self.set_how(doc, i))
        layout.addWidget(self.how)

    @staticmethod
    def choose(doc, uid, on=True):
        for layer in doc.layers:
            if uid is None:
                layer.targets = []
            elif on and uid not in layer.targets:
                layer.targets = layer.targets + [uid]
            elif not on:
                layer.targets = [u for u in layer.targets if u != uid]
        QTimer.singleShot(0, lambda: (doc.commit(), doc.structure.emit(), doc.changed.emit()))

    @staticmethod
    def set_how(doc, value):
        for layer in doc.layers:
            layer.how = value
        doc.commit()
        doc.changed.emit()


class RangeEditor(Group):
    """Edits a list of ranges, on all selected targets at once."""

    def __init__(self, title, doc, lists, loop_only, keep_one=False):
        super().__init__(title, "mask" if "mask" in title else "timing")
        self.doc, self.lists, self.loop_only, self.keep_one = doc, lists, loop_only, keep_one
        form = QFormLayout(self)
        top = QHBoxLayout()
        self.combo = WheelCombo()
        self.add = QPushButton("Add")
        self.delete = QPushButton("Delete")
        self.add.setToolTip("Adds a range in free space. With the playhead inside a range, "
                            "splits that range there.")
        top.addWidget(self.combo, 1)
        top.addWidget(self.add)
        top.addWidget(self.delete)
        form.addRow(top)
        self.start = spin(0, 3600, 0, 0.1, 2, " s")
        self.end = spin(0, 3600, 0, 0.1, 2, " s")
        self.loop = QCheckBox("Repeat")
        self.period = spin(0.05, 3600, 1, 0.1, 2, " s")
        self.ping = QCheckBox("Ping-pong (back and forth)")
        form.addRow(scrub_for("Start", self.start, doc, 0.02), self.start)
        form.addRow(scrub_for("End", self.end, doc, 0.02), self.end)
        if not loop_only:
            form.addRow(self.loop)
        form.addRow(scrub_for("Loop every", self.period, doc, 0.02), self.period)
        form.addRow(self.ping)
        self.combo.currentIndexChanged.connect(lambda _: self.refresh())
        self.add.clicked.connect(self.add_new)
        self.delete.clicked.connect(self.remove)
        for widget, attr in ((self.start, "start"), (self.end, "end"), (self.period, "period")):
            widget.valueChanged.connect(lambda v, attr=attr: self.apply(attr, v))
        self.loop.toggled.connect(lambda v: self.apply("loop", v))
        self.ping.toggled.connect(lambda v: self.apply("pingpong", v))

    def refresh(self):
        lists = self.lists()
        # show the main target's ranges, or another selected one's if it has none
        primary = (lists[0] or max(lists, key=len)) if lists else []
        with QSignalBlocker(self.combo):
            index = max(0, self.combo.currentIndex())
            if self.combo.count() != len(primary):
                self.combo.clear()
                self.combo.addItems([f"Range {i + 1} of {len(primary)}" for i in range(len(primary))])
            self.combo.setCurrentIndex(min(index, len(primary) - 1))
        index = self.combo.currentIndex()
        r = primary[index] if primary else None
        same = [ranges[index] for ranges in lists if 0 <= index < len(ranges)]
        for widget, attr in ((self.start, "start"), (self.end, "end"), (self.period, "period")):
            widget.setEnabled(r is not None)
            with QSignalBlocker(widget):
                widget.setValue(getattr(r, attr) if r else 0)
                widget.set_mixed(len({round(getattr(x, attr), 4) for x in same}) > 1)
        for widget, attr in ((self.loop, "loop"), (self.ping, "pingpong")):
            widget.setEnabled(r is not None)
            with QSignalBlocker(widget):
                widget.setChecked(bool(r) and getattr(r, attr))
        looping = bool(r) and r.loop
        self.period.setEnabled(looping)
        self.ping.setEnabled(looping)
        self.delete.setEnabled(bool(r) and not (self.keep_one and len(primary) <= 1))

    def add_new(self):
        options = {"loop": True} if self.loop_only else {}
        length = max(1.0, self.doc.project.duration / 4)
        lists = self.lists()
        added = [add_range(r, self.doc.time, self.doc.project.duration, length, **options)
                 for r in lists]
        if added and added[0]:
            self.refresh()
            self.combo.setCurrentIndex(next(i for i, r in enumerate(lists[0]) if r is added[0]))
        self.done(("range-add",))

    def remove(self):
        index = self.combo.currentIndex()
        for ranges in self.lists():
            if 0 <= index < len(ranges) and not (self.keep_one and len(ranges) <= 1):
                del ranges[index]
        self.done(None)

    def apply(self, attr, value):
        index = self.combo.currentIndex()
        for ranges in self.lists():
            if not 0 <= index < len(ranges):
                continue
            if attr in ("start", "end"):
                set_range(ranges, ranges[index], **{attr: value})
            else:
                setattr(ranges[index], attr, value)
        self.done(("range", attr, index))

    def done(self, merge):
        self.doc.changed.emit()
        self.doc.commit(merge)


class PropertyPanel(QScrollArea):
    def __init__(self, doc, canvas):
        super().__init__()
        self.doc, self.canvas = doc, canvas
        self.rows, self.editors, self.video = [], [], None
        self.paint = self.targets = None
        self.setWidgetResizable(True)
        self.setHorizontalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        self.guard = WheelGuard(self)
        doc.structure.connect(self.rebuild)
        doc.changed.connect(self.refresh)
        doc.time_changed.connect(self.refresh)
        canvas.brush_changed.connect(self.sync_brush)
        self.rebuild()

    def rebuild(self):
        self.doc.end_interaction()
        self.rows, self.editors, self.video = [], [], None
        self.paint = None
        body = Body(self.doc)
        box = QVBoxLayout(body)
        doc = self.doc
        if doc.project.source is not None:
            self._video_group(box)
        if doc.layer:
            if len(doc.selected) > 1:
                note = QLabel(f"{len(doc.selected)} effects selected. Changes apply to all of them.")
                note.setWordWrap(True)
                box.addWidget(note)
            if doc.common_params():
                if len(doc.project.layers) > 1:          # near the top, where it is seen
                    self.targets = TargetEditor(doc)
                    box.addWidget(self.targets)
                self._property_group(box)
                self._loop_groups(box)
                self._mask_group(box)
            else:
                box.addWidget(QLabel("An effect folder is missing."))
        box.addStretch()
        scrolled = self.verticalScrollBar().value()
        self.setWidget(body)
        self.verticalScrollBar().setValue(scrolled)
        # Never narrower than the content, so nothing gets cut off (big text sizes too).
        # It only ever grows, so choosing or leaving an effect does not move the windows around.
        needed = body.minimumSizeHint().width() + self.verticalScrollBar().sizeHint().width() + 2
        # Every effect fits in this width, so it is reserved from the start and selecting shifts nothing.
        usual = self.fontMetrics().height() * 23
        self.setMinimumWidth(max(needed, usual, self.minimumWidth()))
        self.refresh()

    def refresh(self):
        for r in self.rows:
            r.refresh()
        for e in self.editors:
            e.refresh()
        if self.video:
            for widget, attr in zip(self.video, ("duration", "fps")):
                with QSignalBlocker(widget):
                    widget.setValue(getattr(self.doc.project, attr))
        if self.paint:
            keys = self.doc.layer.mask_keys
            self.mask_info.setText(f"Animated: {len(keys)} keyframe(s)" if keys else "Not animated")
            targets = self.option_keys()
            for attr, combo in self.mask_combos.items():
                combo.setEnabled(bool(targets))
                if targets:
                    found = {getattr(k, attr) for k in targets}
                    with QSignalBlocker(combo):
                        combo.setCurrentIndex(-1 if len(found) > 1 else combo.findData(found.pop()))

    def option_keys(self):
        chosen = [k for _, pid, k in self.doc.keys if pid == MASK]
        return chosen or [k for k in map(self.current_mask_key, self.doc.layers) if k]

    def _video_group(self, box):
        doc = self.doc
        group = Group("Video", "video")
        form = QFormLayout(group)
        duration = spin(0.1, 3600, doc.project.duration, 0.5, 2, " s")
        fps = spin(1, 120, doc.project.fps, 1, 0, " fps")

        timeline = doc.project.timeline
        only = None
        if timeline:
            clips = timeline.clips()
            if len(clips) == 1 and clips[0].kind in ("image", "video") and clips[0].start == 0:
                only = clips[0]
            duration.setEnabled(only is not None)
            if only is None:
                duration.setToolTip("The length follows the video editing timeline.")

        def set_duration(v):
            if only is not None:        # one picture or video: the field sets its length
                if only.kind == "video":
                    v = min(v, max(0.1, only.media_duration - only.src_in))
                only.duration = v
            doc.project.set_duration(v)
            doc.set_time(min(doc.time, v))
            doc.changed.emit()
            doc.commit("duration")

        def set_fps(v):
            doc.project.fps = int(v)
            doc.set_time(doc.time)
            doc.changed.emit()
            doc.commit("fps")

        duration.valueChanged.connect(set_duration)
        fps.valueChanged.connect(set_fps)
        form.addRow(scrub_for("Length", duration, doc, 0.05), duration)
        form.addRow(scrub_for("Frame rate", fps, doc, 0.2), fps)
        self.video = (duration, fps)
        box.addWidget(group)

    def _property_group(self, box):
        doc = self.doc
        names = {l.effect_id for l in doc.layers}
        group = Group(doc.effect.name if len(names) == 1 else "Common properties",
                      "properties", pass_clicks=True)
        group.setToolTip("Click a name to select it; Ctrl/Shift+click selects several.")
        grid = QGridLayout(group)
        for i, param in enumerate(doc.common_params()):
            self.rows.append(ParamRow(doc, param, grid, i * 2, self.canvas))
        if any(p.id == "react" for p in doc.common_params()):
            self.rows.append(SoundTarget(doc, grid, 2 * len(doc.common_params())))
        box.addWidget(group)

    def _loop_groups(self, box):
        doc = self.doc

        def primary_first():
            return sorted(doc.layers, key=lambda l: l is not doc.layer)

        def property_loops():
            pairs = sorted(doc.pairs(), key=lambda c: (c[0] is not doc.layer, c[1].id != doc.param.id))
            return [l.track(p).loops for l, p in pairs]

        editors = [RangeEditor("Effect timing and loop", doc,
                               lambda: [l.ranges for l in primary_first()], False, True),
                   RangeEditor("Loop for selected properties", doc, property_loops, True)]
        warps = [p for p in doc.common_params() if p.type == "warp"]
        if warps:
            editors.append(RangeEditor(
                "Loop for liquify animation", doc,
                lambda: [l.track(p).loops for l, p in
                         sorted(doc.pairs(warps), key=lambda c: c[0] is not doc.layer)], True))
        for editor in editors:
            self.editors.append(editor)
            box.addWidget(editor)

    def _mask_group(self, box):
        c, doc = self.canvas, self.doc
        group = Group("Mask (where it applies)", "mask")
        form = QFormLayout(group)
        self.paint = QPushButton("Paint mask")
        self.paint.setCheckable(True)
        self.paint.setChecked(c.painting)
        self.paint.toggled.connect(self.set_painting)
        form.addRow(self.paint)
        self.erase = QCheckBox("Eraser (or use right mouse button)")
        self.erase.setChecked(c.erase)
        self.erase.toggled.connect(lambda v: setattr(c, "erase", v))
        show = QCheckBox("Show mask in red")
        show.setChecked(c.show_mask)
        show.toggled.connect(lambda v: (setattr(c, "show_mask", v), c.refresh()))
        self.size = spin(2, 1000, c.radius, 5, 0, " px")
        self.size.valueChanged.connect(lambda v: (setattr(c, "radius", v), c.update()))
        soft = QSlider(Qt.Horizontal)
        soft.setRange(0, 100)
        soft.setValue(round(c.softness * 100))
        soft.valueChanged.connect(lambda v: (setattr(c, "softness", v / 100), c.update()))
        form.addRow(self.erase)
        form.addRow(show)
        form.addRow(scrub_for("Radius", self.size, doc, 1),
                    with_reset(self.size, lambda: self.size.setValue(60))[0])
        form.addRow(scrub_for("Softness", soft, doc, 0.5), with_reset(soft, lambda: soft.setValue(50))[0])
        row = QHBoxLayout()
        for text, kind in (("Everywhere", "full"), ("Clear", "clear"), ("Invert", "invert")):
            b = QPushButton(text)
            b.clicked.connect(lambda _=False, kind=kind: self.set_mask(kind))
            row.addWidget(b)
        form.addRow(row)
        add = QPushButton("Add mask keyframe at playhead")
        add.clicked.connect(self.add_mask_key)
        self.mask_info = QLabel()
        form.addRow(add)
        form.addRow(self.mask_info)
        self.mask_combos = {}
        for attr, title, choices in keyops.MASK_OPTIONS:
            combo = WheelCombo()
            combo.setPlaceholderText("multiple values")
            for value, name in choices:
                combo.addItem(name, value)
            combo.setToolTip("Applies to the selected mask keyframes, or else to the one at or "
                             "before the playhead. It describes the way to the next keyframe.")
            combo.currentIndexChanged.connect(
                lambda _, a=attr, c=combo: keyops.set_mask_option(doc, a, c.currentData(),
                                                                  self.option_keys()))
            self.mask_combos[attr] = combo
            form.addRow(title, combo)
        box.addWidget(group)
        loops = RangeEditor("Loop for mask animation", doc,
                            lambda: [l.mask_loops for l in
                                     sorted(doc.layers, key=lambda l: l is not doc.layer)], True)
        self.editors.append(loops)
        box.addWidget(loops)

    def current_mask_key(self, layer=None):
        """The mask keyframe at or before the playhead."""
        layer = layer or self.doc.layer
        t = layer.mask_time(self.doc.time)
        before = [k for k in layer.mask_keys if k.t <= t + self.doc.tol]
        return before[-1] if before else (layer.mask_keys[0] if layer.mask_keys else None)

    def add_mask_key(self):
        doc = self.doc
        w, h = doc.project.size
        new = []
        for layer in doc.layers:
            mask = layer.mask_at(doc.time)
            if mask is None:
                mask = np.full((h, w), 255, np.uint8)
            new.append((layer, MASK, layer.set_mask_key(doc.key_time(layer, MASK), mask, doc.tol)))
        if new:
            doc.keys = new
            doc.changed.emit()
            doc.commit()

    def set_painting(self, on):
        self.canvas.painting = on
        self.canvas.setCursor(Qt.CrossCursor if on else Qt.ArrowCursor)
        self.canvas.refresh()
        self.canvas.paint_toggled.emit()
        if on:
            QTimer.singleShot(0, self.show_mask_group)

    def show_mask_group(self):
        if self.paint:
            self.ensureWidgetVisible(self.paint.parentWidget(), 0, 0)

    def set_mask(self, kind):
        doc = self.doc
        w, h = doc.project.size
        for layer in doc.layers:
            old = layer.mask_at(doc.time)
            if kind == "full":
                new = np.full((h, w), 255, np.uint8) if layer.mask_keys else None
            elif kind == "clear" or old is None:
                new = np.zeros((h, w), np.uint8)
            else:
                new = 255 - old
            if layer.mask_keys:
                layer.set_mask_key(doc.key_time(layer, MASK), new, doc.tol)
            else:
                layer.mask = new
        doc.changed.emit()
        doc.commit()

    def sync_brush(self):
        if self.paint:
            with QSignalBlocker(self.size):
                self.size.setValue(self.canvas.radius)
