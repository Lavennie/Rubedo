"""Layer list and property editor."""
from PySide6.QtCore import Qt, QSignalBlocker, QTimer
from PySide6.QtWidgets import (QWidget, QVBoxLayout, QHBoxLayout, QGridLayout, QLabel, QSlider,
                               QDoubleSpinBox, QCheckBox, QComboBox, QPushButton, QToolButton,
                               QListWidget, QListWidgetItem, QScrollArea, QGroupBox, QFormLayout)


class LayerPanel(QWidget):
    def __init__(self, doc):
        super().__init__()
        self.doc = doc
        box = QVBoxLayout(self)
        box.addWidget(QLabel("Effects (applied top to bottom)"))
        self.list = QListWidget()
        box.addWidget(self.list)
        row = QHBoxLayout()
        self.buttons = []
        for text, tip, fn in (("Up", "Apply earlier", lambda: self.move(-1)),
                              ("Down", "Apply later", lambda: self.move(1)),
                              ("Copy", "Duplicate this effect", self.duplicate),
                              ("Remove", "Remove this effect", self.remove)):
            b = QPushButton(text)
            b.setToolTip(tip)
            b.clicked.connect(fn)
            row.addWidget(b)
            self.buttons.append(b)
        box.addLayout(row)
        self.list.currentRowChanged.connect(self.on_row)
        self.list.itemChanged.connect(self.on_item)
        doc.structure.connect(self.rebuild)
        self.rebuild()

    def rebuild(self):
        with QSignalBlocker(self.list):
            self.list.clear()
            for layer in self.doc.project.layers:
                name = layer.name if layer.effect_id in self.doc.effects else f"{layer.name} (missing)"
                item = QListWidgetItem(name)
                item.setFlags(item.flags() | Qt.ItemIsUserCheckable)
                item.setCheckState(Qt.Checked if layer.enabled else Qt.Unchecked)
                self.list.addItem(item)
            self.list.setCurrentRow(self.doc.layer_index)
        for b in self.buttons:
            b.setEnabled(self.doc.layer is not None)

    def on_row(self, row):
        if row >= 0 and row != self.doc.layer_index:
            self.doc.select(row)

    def on_item(self, item):
        layer = self.doc.project.layers[self.list.row(item)]
        layer.enabled = item.checkState() == Qt.Checked
        self.doc.changed.emit()
        self.doc.commit()

    def move(self, d):
        i, ls = self.doc.layer_index, self.doc.project.layers
        if 0 <= i + d < len(ls):
            ls[i], ls[i + d] = ls[i + d], ls[i]
            self.doc.select(i + d)
            self.doc.commit()

    def duplicate(self):
        from ..model import Layer
        src = self.doc.layer
        if src:
            import json
            copy = Layer.from_dict(json.loads(json.dumps(src.to_dict())), src.mask)
            self.doc.project.layers.insert(self.doc.layer_index + 1, copy)
            self.doc.select(self.doc.layer_index + 1)
            self.doc.commit()

    def remove(self):
        if self.doc.layer:
            del self.doc.project.layers[self.doc.layer_index]
            self.doc.select(self.doc.layer_index)
            self.doc.commit()


def spin(lo, hi, value, step, decimals=2, suffix=""):
    s = QDoubleSpinBox()
    s.setDecimals(decimals)
    s.setRange(lo, hi)
    s.setSingleStep(step)
    s.setValue(value)
    s.setSuffix(suffix)
    s.setKeyboardTracking(False)
    return s


class ParamRow:
    """Slider + number box + keyframe button for one property."""
    TICKS = 1000

    def __init__(self, doc, param, grid, row):
        self.doc, self.param = doc, param
        label = QLabel(param.label)
        self.key = QToolButton()
        self.key.setText("◇")
        self.key.setToolTip("Add / remove a keyframe at the playhead")
        self.key.clicked.connect(self.toggle_key)
        grid.addWidget(label, row, 0, 1, 2)
        grid.addWidget(self.key, row, 2)
        self.slider = None
        if param.type == "bool":
            self.editor = QCheckBox("On")
            self.editor.toggled.connect(lambda v: self.edit(int(v)))
        elif param.type == "choice":
            self.editor = QComboBox()
            self.editor.addItems(param.options)
            self.editor.currentIndexChanged.connect(self.edit)
        else:
            self.editor = spin(param.min, param.max, param.default, param.step,
                               0 if param.type == "int" else 2)
            self.editor.valueChanged.connect(self.edit)
            self.slider = QSlider(Qt.Horizontal)
            self.slider.setRange(0, self.TICKS)
            self.slider.valueChanged.connect(self.slid)
            self.slider.sliderReleased.connect(doc.commit)
        if self.slider:
            grid.addWidget(self.slider, row + 1, 0)
            grid.addWidget(self.editor, row + 1, 1, 1, 2)
        else:
            grid.addWidget(self.editor, row + 1, 0, 1, 3)

    def slid(self, tick):
        p = self.param
        self.edit(p.min + (p.max - p.min) * tick / self.TICKS)

    def edit(self, value):
        self.doc.param_id = self.param.id
        self.doc.set_value(self.param, value)
        if not (self.slider and self.slider.isSliderDown()):
            self.doc.commit(("value", self.doc.layer_index, self.param.id))

    def toggle_key(self):
        doc = self.doc
        doc.param_id = self.param.id
        track = doc.layer.track(self.param)
        k = track.key_at(doc.key_time, 0.5 / doc.project.fps)
        if k:
            track.remove(k)
        else:
            mode = "hold" if self.param.type in ("bool", "choice") else None
            track.set_key(doc.key_time, doc.layer.value(self.param, doc.time), mode)
        doc.changed.emit()
        doc.commit()

    def refresh(self):
        doc = self.doc
        v = doc.layer.value(self.param, doc.time)
        with QSignalBlocker(self.editor):
            if self.param.type == "bool":
                self.editor.setChecked(bool(v))
            elif self.param.type == "choice":
                self.editor.setCurrentIndex(v)
            else:
                self.editor.setValue(v)
        if self.slider and not self.slider.isSliderDown():
            with QSignalBlocker(self.slider):
                span = self.param.max - self.param.min
                self.slider.setValue(round((v - self.param.min) / span * self.TICKS) if span else 0)
        track = doc.layer.track(self.param)
        here = track.key_at(doc.key_time, 0.5 / doc.project.fps)
        self.key.setText("◆" if here else "◇")
        self.key.setStyleSheet("color: #ffc43d;" if track.animated else "")


class PropertyPanel(QScrollArea):
    def __init__(self, doc, canvas):
        super().__init__()
        self.doc, self.canvas = doc, canvas
        self.rows = []
        self.times = None
        self.setWidgetResizable(True)
        self.setHorizontalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        doc.structure.connect(self.rebuild)
        doc.changed.connect(self.refresh)
        doc.time_changed.connect(self.refresh)
        canvas.brush_changed.connect(self.sync_brush)
        self.rebuild()

    def refresh(self):
        for r in self.rows:
            r.refresh()
        if self.times:      # video length can change the effect's end
            for widget, attr in zip(self.times, ("start", "end")):
                with QSignalBlocker(widget):
                    widget.setValue(getattr(self.doc.layer, attr))

    def rebuild(self):
        self.rows = []
        self.times = None
        body = QWidget()
        box = QVBoxLayout(body)
        self.setWidget(body)
        doc = self.doc
        if doc.project.image is not None:
            self._project_group(box)
        if doc.layer:
            if doc.effect:
                self._property_group(box)
                self._timing_group(box)
                self._mask_group(box)
            else:
                box.addWidget(QLabel(f"The effect folder '{doc.layer.effect_id}' was not found."))
        box.addStretch()

    def _project_group(self, box):
        doc = self.doc
        form = QFormLayout()
        group = QGroupBox("Video")
        group.setLayout(form)
        duration = spin(0.1, 600, doc.project.duration, 0.5, 2, " s")
        fps = spin(1, 120, doc.project.fps, 1, 0, " fps")

        def set_duration(v):
            old = doc.project.duration
            for layer in doc.project.layers:
                if layer.end >= old - 1e-6:     # ran to the end: keep doing so
                    layer.end = v
            doc.project.duration = v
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
        form.addRow("Length", duration)
        form.addRow("Frame rate", fps)
        box.addWidget(group)

    def _property_group(self, box):
        group = QGroupBox(self.doc.effect.name)
        group.setToolTip(self.doc.effect.description)
        grid = QGridLayout(group)
        for i, param in enumerate(self.doc.effect.params):
            self.rows.append(ParamRow(self.doc, param, grid, i * 2))
        self.refresh()
        box.addWidget(group)

    def _timing_group(self, box):
        doc, layer = self.doc, self.doc.layer
        group = QGroupBox("Timing and loop")
        form = QFormLayout(group)
        start = spin(0, 600, layer.start, 0.1, 2, " s")
        end = spin(0, 600, layer.end, 0.1, 2, " s")
        loop = QCheckBox("Repeat")
        loop.setChecked(layer.loop)
        period = spin(0.05, 600, layer.period, 0.1, 2, " s")
        ping = QCheckBox("Ping-pong (back and forth)")
        ping.setChecked(layer.pingpong)
        period.setEnabled(layer.loop)
        ping.setEnabled(layer.loop)

        def apply(attr, value):
            if attr == "start":
                value = min(value, layer.end)
            if attr == "end":
                value = max(value, layer.start)
            setattr(layer, attr, value)
            period.setEnabled(layer.loop)
            ping.setEnabled(layer.loop)
            for widget, v in ((start, layer.start), (end, layer.end)):
                with QSignalBlocker(widget):
                    widget.setValue(v)
            doc.changed.emit()
            doc.commit(("timing", attr))

        start.valueChanged.connect(lambda v: apply("start", v))
        end.valueChanged.connect(lambda v: apply("end", v))
        loop.toggled.connect(lambda v: apply("loop", v))
        period.valueChanged.connect(lambda v: apply("period", v))
        ping.toggled.connect(lambda v: apply("pingpong", v))
        self.times = (start, end)
        form.addRow("Start", start)
        form.addRow("End", end)
        form.addRow(loop)
        form.addRow("Loop every", period)
        form.addRow(ping)
        box.addWidget(group)

    def _mask_group(self, box):
        c = self.canvas
        group = QGroupBox("Mask (where it applies)")
        form = QFormLayout(group)
        self.paint = QPushButton("Paint mask (B)")
        self.paint.setCheckable(True)
        self.paint.setChecked(c.painting)
        self.paint.toggled.connect(self.set_painting)
        form.addRow(self.paint)
        erase = QCheckBox("Eraser (or use right mouse button)")
        erase.setChecked(c.erase)
        erase.toggled.connect(lambda v: setattr(c, "erase", v))
        show = QCheckBox("Show mask in red")
        show.setChecked(c.show_mask)
        show.toggled.connect(lambda v: (setattr(c, "show_mask", v), c.refresh()))
        self.size = spin(2, 1000, c.radius, 5, 0, " px")
        self.size.valueChanged.connect(lambda v: (setattr(c, "radius", v), c.update()))
        self.soft = QSlider(Qt.Horizontal)
        self.soft.setRange(0, 100)
        self.soft.setValue(round(c.softness * 100))
        self.soft.valueChanged.connect(lambda v: (setattr(c, "softness", v / 100), c.update()))
        form.addRow(erase)
        form.addRow(show)
        form.addRow("Radius", self.size)
        form.addRow("Softness", self.soft)
        row = QHBoxLayout()
        for text, fn in (("Everywhere", lambda m, shape: None),
                         ("Clear", lambda m, shape: _np().zeros(shape, "float32")),
                         ("Invert", lambda m, shape: _np().zeros(shape, "float32") if m is None
                          else 1 - m)):
            b = QPushButton(text)
            b.clicked.connect(lambda _=False, fn=fn: self.set_mask(fn))
            row.addWidget(b)
        form.addRow(row)
        box.addWidget(group)

    def set_painting(self, on):
        self.canvas.painting = on
        self.canvas.setCursor(Qt.CrossCursor if on else Qt.ArrowCursor)
        self.canvas.refresh()
        self.canvas.paint_toggled.emit()
        if on:
            QTimer.singleShot(0, self.show_mask_group)

    def show_mask_group(self):
        if self.doc.effect:
            self.ensureWidgetVisible(self.paint.parentWidget(), 0, 0)

    def set_mask(self, fn):
        layer = self.doc.layer
        layer.mask = fn(layer.mask, self.doc.project.image.shape[:2])
        self.doc.changed.emit()
        self.doc.commit()

    def sync_brush(self):
        if self.doc.effect:
            with QSignalBlocker(self.size):
                self.size.setValue(self.canvas.radius)


def _np():
    import numpy
    return numpy
