"""Right-hand panel of the video editor: what the selected clips are."""
import copy

from PySide6.QtCore import Qt, QSignalBlocker
from PySide6.QtGui import QFontDatabase
from PySide6.QtWidgets import (QScrollArea, QVBoxLayout, QGridLayout, QFormLayout, QLabel, QPushButton,
                               QCheckBox, QPlainTextEdit)

from ..edit.model import (FITS, SINGER_COLORS, SINGER_HEIGHTS, TEXT_STYLE, solid_color, solid_image,
                          covering, covered, shared_transition)
from .color_picker import HexColorButton
from .panels import Group, Body, ParamRow, WheelGuard, with_reset
from .widgets import spin, scrub_for, WheelCombo

FIT_NAMES = {"fit": "Fit inside the picture", "fill": "Fill the picture (crops)",
             "stretch": "Stretch", "original": "Original size"}


def color_button(get, set_, hold=None):
    return HexColorButton(get, set_, hold)


class ClipPanel(QScrollArea):
    def __init__(self, page):
        super().__init__()
        self.page, self.doc, self.clips_doc = page, page.doc, page.clip_doc
        self.rows, self.refreshers = [], []
        self.text_edit = None
        self.whole_track = True
        self.setWidgetResizable(True)
        self.setHorizontalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        self.guard = WheelGuard(self)
        self.clips_doc.structure.connect(self.rebuild)
        self.clips_doc.changed.connect(self.refresh)
        self.clips_doc.time_changed.connect(self.refresh)
        self.rebuild()

    def clips(self):
        return self.clips_doc.selected_clips()

    def rebuild(self):
        self.doc.end_interaction()
        self.rows, self.refreshers, self.text_edit = [], [], None
        body = Body(self.clips_doc)
        box = QVBoxLayout(body)
        clips = self.clips()
        if not clips:
            self.canvas_group(box)
        else:
            if len(clips) > 1:
                note = QLabel(f"{len(clips)} clips selected. Changes apply to all of them.")
                note.setWordWrap(True)
                box.addWidget(note)
            if all(c.kind == "text" for c in clips):
                self.text_group(box, clips)
            self.clip_group(box, clips)
            if self.clips_doc.common_params():
                self.animation_group(box)
            self.fade_group(box, clips)
        box.addStretch()
        scrolled = self.verticalScrollBar().value()
        self.setWidget(body)
        self.verticalScrollBar().setValue(scrolled)
        self.setMinimumWidth(min(460, body.minimumSizeHint().width()
                                 + self.verticalScrollBar().sizeHint().width() + 2))
        self.refresh()

    def refresh(self):
        for row in self.rows:
            row.refresh()
        for fn in self.refreshers:
            fn()

    def change(self, fn, merge):
        for clip in self.clips():
            fn(clip)
        self.page.done(merge)

    def hold_colors(self):
        """Before a color is previewed: remembers everything a color can change, without undo
        steps, and returns the function that puts it back."""
        timeline, doc = self.doc.project.timeline, self.doc
        names = ("image", "style", "transition", "transition_params", "transition_out",
                 "transition_out_params")
        clips = [(c, {n: copy.copy(getattr(c, n)) for n in names}) for c in timeline.clips()]
        tracks = [(t, dict(t.style), [dict(s) for s in t.singers]) for t in timeline.tracks]
        doc.interacting = True

        def restore():
            for clip, values in clips:
                for name, value in values.items():
                    setattr(clip, name, value)
            for track, style, singers in tracks:
                track.style = style
                track.singers[:] = singers
            doc.interacting = False
            doc.changed.emit()
        return restore

    # -- fields -------------------------------------------------------------------
    def resettable(self, widget, changed, reset):
        """The field with a reset button, which is lit when `changed()`."""
        holder, button = with_reset(widget, reset)
        self.refreshers.append(lambda: button.setEnabled(bool(self.clips()) and changed()))
        return holder

    def defaulted(self, widget, get, set_, default, merge):
        return self.resettable(
            widget, lambda: any(get(c) != default for c in self.clips()),
            lambda: self.change(lambda c: set_(c, default), (merge, "reset")))

    def number(self, form, label, lo, hi, step, decimals, suffix, get, set_, merge, default=None):
        widget = spin(lo, hi, 0, step, decimals, suffix)

        def refresh():
            values = [get(c) for c in self.clips()]
            if not values:
                return
            with QSignalBlocker(widget):
                widget.setValue(values[-1])
                widget.set_mixed(max(values) - min(values) > 1e-4)
        widget.valueChanged.connect(lambda v: self.change(lambda c: set_(c, v), (merge,)))
        self.refreshers.append(refresh)
        form.addRow(scrub_for(label, widget, self.doc, step / 5),
                    widget if default is None else self.defaulted(widget, get, set_, default, merge))
        return widget

    def choice(self, form, label, options, get, set_, merge, default=None):
        """options: [(value, name)]"""
        widget = WheelCombo()
        for value, name in options:
            widget.addItem(name, value)
        widget.setPlaceholderText("multiple values")

        def refresh():
            values = {get(c) for c in self.clips()}
            with QSignalBlocker(widget):
                widget.setCurrentIndex(widget.findData(next(iter(values))) if len(values) == 1 else -1)
        widget.currentIndexChanged.connect(
            lambda i: i >= 0 and self.change(lambda c: set_(c, widget.itemData(i)), (merge,)))
        self.refreshers.append(refresh)
        form.addRow(label, widget if default is None else self.defaulted(widget, get, set_, default, merge))
        return widget

    # -- groups ---------------------------------------------------------------------
    def canvas_group(self, box):
        group = Group("Project", "video")
        form = QFormLayout(group)
        info = QLabel()
        info.setWordWrap(True)

        def refresh():
            tl = self.doc.project.timeline
            info.setText(f"{tl.width} x {tl.height}, {self.doc.project.fps} fps, "
                         f"{self.doc.project.duration:.2f} s" if tl else "No project yet")
        self.refreshers.append(refresh)
        form.addRow(info)
        button = QPushButton("Project settings…")
        button.clicked.connect(self.page.project_settings)
        form.addRow(button)
        hint = QLabel("Select a clip on the timeline to edit it.\n\nRight-click the timeline to add "
                      "tracks, text or lyrics.")
        hint.setWordWrap(True)
        form.addRow(hint)
        box.addWidget(group)

    def clip_group(self, box, clips):
        names = {c.name for c in clips}
        group = Group("Clip", "video")
        form = QFormLayout(group)
        title = QLabel(names.pop() if len(names) == 1 else "multiple values")
        title.setWordWrap(True)
        if clips[-1].kind != "text":
            form.addRow(title)
        fps = self.doc.project.fps
        self.number(form, "Start", 0, 36000, 0.1, 2, " s", lambda c: c.start,
                    lambda c, v: self.page.move_to(c, v), "clip-start")
        self.number(form, "Length", 1 / fps, 36000, 0.1, 2, " s", lambda c: c.duration,
                    self.page.set_length, "clip-length")
        if all(c.media_duration for c in clips):
            self.number(form, "Skip into file", 0, 36000, 0.1, 2, " s", lambda c: c.src_in,
                        self.page.set_src_in, "clip-in", 0.0)
        if all(solid_color(c) for c in clips):
            button = color_button(lambda: solid_color(self.clips()[-1]) if self.clips() else "#000000",
                                  lambda v: self.change(lambda c: setattr(c, "image", solid_image(v)),
                                                        ("color",)), self.hold_colors)
            self.refreshers.append(lambda: self.clips() and solid_color(self.clips()[-1]) and button.refresh())
            form.addRow("Color", button)
        elif all(c.kind in ("video", "image") for c in clips):
            self.choice(form, "Scaling", [(f, FIT_NAMES[f]) for f in FITS], lambda c: c.fit,
                        lambda c, v: setattr(c, "fit", v), "fit", "fit")
        box.addWidget(group)

    def animation_group(self, box):
        doc = self.clips_doc
        group = Group("Animation", "properties", pass_clicks=True)
        group.setToolTip("Drag a name to change it, press the diamond to add a keyframe.")
        grid = QGridLayout(group)
        for i, param in enumerate(doc.common_params()):
            self.rows.append(ParamRow(doc, param, grid, i * 2))
        box.addWidget(group)

    def fade_group(self, box, clips):
        group = Group("Fades and transition", "timing")
        form = QFormLayout(group)
        self.number(form, "Fade in", 0, 60, 0.1, 2, " s", lambda c: c.fade_in,
                    lambda c, v: setattr(c, "fade_in", min(v, c.duration)), "fade-in", 0.0)
        self.number(form, "Fade out", 0, 60, 0.1, 2, " s", lambda c: c.fade_out,
                    lambda c, v: setattr(c, "fade_out", min(v, c.duration)), "fade-out", 0.0)
        if all(c.kind != "audio" for c in clips):
            self.transition_rows(form, clips, "transition", "transition_len", "transition_params",
                                 "Comes in with",
                                 "Where this clip covers the one before it, this runs over the covered part.")
            self.transition_rows(form, clips, "transition_out", "transition_out_len", "transition_out_params",
                                 "Leaves with", "Used where nothing covers the end of this clip.")
        box.addWidget(group)

    def overlap(self, clip, side):
        """(first, second) when this side of the clip is covered by, or covers, another clip."""
        clips = self.doc.project.timeline.find(clip.uid)[0].clips
        if side == "transition":
            other = covered(clips, clip)
            return (other, clip) if other else None
        other = covering(clips, clip)
        return (clip, other) if other else None

    def transition_rows(self, form, clips, attr, length, params, title, tip):
        # Where two clips overlap, "leaves with" of one and "comes in with" of the other are the
        # same transition, so both are read and written together.
        def name_of(c):
            pair = self.overlap(c, attr)
            return shared_transition(*pair)[0] if pair else getattr(c, attr)

        def values_of(c):
            pair = self.overlap(c, attr)
            return shared_transition(*pair)[1] if pair else getattr(c, params)

        def put(c, name, values):
            pair = self.overlap(c, attr)
            if pair:
                first, second = pair
                first.transition_out, first.transition_out_params = name, dict(values)
                second.transition, second.transition_params = name, dict(values)
            else:
                setattr(c, attr, name)
                setattr(c, params, dict(values))

        def pick(c, v):
            if name_of(c) != v:
                put(c, v, {})
        pairs = [self.overlap(c, attr) for c in clips]
        options = [(t.id, t.name) for t in self.page.transitions.values()]
        if not all(pairs):
            options.insert(0, ("", "None"))
        combo = self.choice(form, title, options, name_of, pick, attr)
        combo.setToolTip("The two clips overlap: this is the one transition between them."
                         if all(pairs) else tip)
        combo.currentIndexChanged.connect(lambda _: self.rebuild_later())

        def watch(before=[p is not None for p in pairs]):
            now = [self.overlap(c, attr) is not None for c in self.clips()]
            if len(now) == len(before) and now != before and not self.doc.interacting:
                before[:] = now
                self.rebuild_later()
        self.refreshers.append(watch)
        ids = {name_of(c) for c in clips}
        effect = self.page.transitions.get(ids.pop()) if len(ids) == 1 else None
        if not effect:
            return
        if all(pairs):
            form.addRow("Lasts", QLabel("as long as the overlap"))
        else:
            self.number(form, "Lasts", 0.05, 30, 0.1, 2, " s", lambda c: getattr(c, length),
                        lambda c, v: setattr(c, length, v), length, 0.8)
        for param in effect.params:
            def get(c, p=param):
                return p.clamp(values_of(c).get(p.id, p.default))

            def set_(c, v, p=param):
                put(c, name_of(c), {**values_of(c), p.id: p.clamp(v)})
            merge = attr + param.id
            if param.type == "choice":
                self.choice(form, param.label, list(enumerate(param.options)), get, set_, merge, param.default)
            elif param.type == "bool":
                self.choice(form, param.label, [(0, "No"), (1, "Yes")], get, set_, merge, param.default)
            elif param.type == "color":
                button = color_button(lambda g=get: f"#{g(self.clips()[-1]):06x}",
                                      lambda v, s=set_, m=merge: self.change(
                                          lambda c: s(c, int(v.lstrip("#")[-6:], 16)), (m,)),
                                      self.hold_colors)
                self.refreshers.append(lambda b=button: self.clips() and b.refresh())
                form.addRow(param.label, self.defaulted(button, get, set_, param.default, merge))
            else:
                self.number(form, param.label, param.min, param.max, param.step or 0.05,
                            0 if param.type == "int" else 3 if param.step < 0.01 else 2, "", get, set_, merge,
                            param.default)

    def rebuild_later(self):
        from PySide6.QtCore import QTimer
        QTimer.singleShot(0, self.rebuild)

    def text_group(self, box, clips):
        first = clips[-1]
        track = self.doc.project.timeline.find(first.uid)[0]
        lyrics = track.kind == "lyrics"
        group = Group("Text", "mask")
        form = QFormLayout(group)
        edit = self.text_edit = QPlainTextEdit()
        edit.setFixedHeight(edit.fontMetrics().height() * 3 + 16)
        edit.setTabChangesFocus(True)

        def refresh_text():
            texts = {c.text for c in self.clips()}
            with QSignalBlocker(edit):
                if len(texts) > 1:
                    edit.setPlaceholderText("multiple values")
                    if not edit.hasFocus():
                        edit.setPlainText("")
                elif edit.toPlainText() != next(iter(texts), ""):
                    edit.setPlainText(next(iter(texts), ""))

        def typed():
            text = edit.toPlainText()
            self.change(lambda c: (setattr(c, "text", text), setattr(c, "name", text[:40])), ("text",))
        edit.textChanged.connect(typed)
        self.refreshers.append(refresh_text)
        form.addRow(edit)

        if lyrics:
            singers = [(i, s["name"]) for i, s in enumerate(track.singers)]
            if all(self.doc.project.timeline.find(c.uid)[0] is track for c in clips):
                self.choice(form, "Singer", singers, lambda c: c.lane,
                            lambda c, v: self.page.set_singer(c, v), "singer")
            whole = QCheckBox("Style changes apply to the whole lyrics track")
            whole.setChecked(self.whole_track)
            whole.toggled.connect(lambda v: (setattr(self, "whole_track", v), self.rebuild_later()))
            form.addRow(whole)
        shared = lyrics and self.whole_track

        def style_of(c):
            return self.page.composer().text_style(self.doc.project.timeline.find(c.uid)[0], c)

        def set_style(key, value):
            if shared:
                track.style = {**track.style, key: value}
                for c in track.clips:
                    c.style = {k: v for k, v in c.style.items() if k != key}
                self.page.done(("style", key))
            else:
                self.change(lambda c: setattr(c, "style", {**c.style, key: value}), ("style", key))

        def usual(c, key):
            """What a style setting returns to when reset."""
            if lyrics and not shared:
                return track.style.get(key, TEXT_STYLE[key])
            return TEXT_STYLE[key]

        def reset_style(key):
            if shared:
                track.style = {k: v for k, v in track.style.items() if k != key}
                for c in track.clips:
                    c.style = {k: v for k, v in c.style.items() if k != key}
                self.page.done(("style-reset", key))
            else:
                self.change(lambda c: setattr(c, "style", {k: v for k, v in c.style.items() if k != key}),
                            ("style-reset", key))

        def with_style_reset(widget, key):
            return self.resettable(widget, lambda: any(style_of(c)[key] != usual(c, key) for c in self.clips()),
                                   lambda: reset_style(key))

        font = WheelCombo()
        font.addItem("(default)", "")
        for family in QFontDatabase.families():
            font.addItem(family, family)
        font.setPlaceholderText("multiple values")
        font.currentIndexChanged.connect(lambda i: i >= 0 and set_style("font", font.itemData(i)))

        def refresh_font():
            values = {style_of(c)["font"] for c in self.clips()}
            with QSignalBlocker(font):
                font.setCurrentIndex(font.findData(next(iter(values))) if len(values) == 1 else -1)
        self.refreshers.append(refresh_font)
        form.addRow("Font", with_style_reset(font, "font"))
        for label, key, lo, hi, step in (("Size (% of height)", "size", 1, 60, 0.5),
                                         ("Outline", "outline", 0, 40, 1)):
            widget = spin(lo, hi, 0, step, 1)

            def refresh(widget=widget, key=key):
                values = [style_of(c)[key] for c in self.clips()]
                if values:
                    with QSignalBlocker(widget):
                        widget.setValue(values[-1])
                        widget.set_mixed(max(values) != min(values))
            widget.valueChanged.connect(lambda v, key=key: set_style(key, v))
            self.refreshers.append(refresh)
            form.addRow(scrub_for(label, widget, self.doc, step / 4), with_style_reset(widget, key))
        for label, key in (("Bold", "bold"), ("Italic", "italic"), ("Background box", "box")):
            check = QCheckBox(label)

            def refresh(check=check, key=key):
                with QSignalBlocker(check):
                    check.setChecked(all(style_of(c)[key] for c in self.clips()))
            check.clicked.connect(lambda v, key=key: set_style(key, v))
            self.refreshers.append(refresh)
            form.addRow(with_style_reset(check, key))

        for label, key in (("Text color", "color"), ("Outline color", "outline_color"),
                           ("Box color", "box_color")):
            if lyrics and key == "color":
                def set_color(value):
                    for lane in {c.lane for c in self.clips()}:
                        track.singers[lane]["color"] = value
                    for c in track.clips:
                        c.style = {k: v for k, v in c.style.items() if k != "color"}
                    self.page.done(("singer-color",))
                button = color_button(lambda: track.singers[min(first.lane, len(track.singers) - 1)]["color"],
                                      set_color, self.hold_colors)
                label = "Singer's color"
                lane = min(first.lane, len(track.singers) - 1)
                original = SINGER_COLORS[lane % len(SINGER_COLORS)]
                holder = self.resettable(
                    button, lambda lane=lane, original=original: track.singers[lane]["color"] != original,
                    lambda set_color=set_color, original=original: set_color(original))
            else:
                button = color_button(lambda key=key: style_of(first)[key],
                                      lambda v, key=key: set_style(key, v), self.hold_colors)
                holder = with_style_reset(button, key)
            self.refreshers.append(lambda b=button: self.clips() and b.refresh())
            form.addRow(label, holder)
        if lyrics:
            height = spin(-50, 50, 0, 1, 1, " %")
            height.setToolTip("Where this singer's lines appear: negative is above the middle.")

            def refresh_height():
                with QSignalBlocker(height):
                    height.setValue(track.singers[min(first.lane, len(track.singers) - 1)]["y"])

            def set_height(v):
                track.singers[first.lane]["y"] = v
                self.page.done(("singer-y",))
            height.valueChanged.connect(set_height)
            self.refreshers.append(refresh_height)
            lane = min(first.lane, len(track.singers) - 1)
            original = SINGER_HEIGHTS[lane % len(SINGER_HEIGHTS)]
            form.addRow(scrub_for("Singer's height", height, self.doc, 0.3),
                        self.resettable(height, lambda: track.singers[lane]["y"] != original,
                                        lambda: set_height(original)))
        box.addWidget(group)
