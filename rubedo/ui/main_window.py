"""Main window: menus, toolbar, playback, files and export."""
import shutil
import tempfile
import sys
from pathlib import Path

from PySide6.QtCore import Qt, QTimer, QElapsedTimer, QThread, Signal, QUrl, QEvent
from PySide6.QtGui import (QAction, QKeySequence, QIcon, QImageReader, QDesktopServices, QPainter)
from PySide6.QtWidgets import (QLabel, QApplication, QMainWindow, QSplitter, QFileDialog, QMessageBox,
                               QScrollArea, QDialog, QProgressDialog,
                               QWidget, QMenu, QToolButton, QScrollBar, QVBoxLayout,
                               QHBoxLayout, QStackedWidget, QButtonGroup)

from .. import association
from .. import export as exporter
from .. import gpu as gpus
from .. import hotkeys, themes
from .. import analysis
from ..audio import AudioPlayer
from ..edit import sound, transitions as transition_plugins
from ..edit.model import AUDIO_EXT, solid_clip
from ..store import Settings
from ..media import IMAGE_EXT, VIDEO_EXT
from ..model import Project, Layer
from ..plugins import discover
from .. import splash, updates, PROJECT_EXTS, APP_ID, VERSION
from . import handles
from ..render import Renderer
from . import color_picker, commands, keyops
from .canvas import Canvas
from .curve_editor import CurveEditor
from .document import Document
from .edit_dialogs import ProjectDialog, run_busy
from .export_dialog import ExportDialog
from .widgets import effect_icon
from .effect_search import EffectSearch
from .handles import EffectHandles
from .editor_page import EditorPage
from .layer_list import LayerPanel
from .panels import PropertyPanel
from .settings_dialog import SettingsDialog, CurveDialog
from .timeline import DopeSheet
from .updating import Updating
from .about import AboutDialog

ROOT = Path(__file__).resolve().parents[2]
EFFECTS_DIR = ROOT / "effects"
DATA_DIR = ROOT / "userdata"


def category_menus(menu, categories):
    """One submenu per category. "Group/Sub" nests Sub inside Group."""
    made, result = {}, {}
    for category in sorted(categories, key=str.lower):
        parent, path = menu, ""
        for part in [p for p in category.split("/") if p] or ["Effects"]:
            path += "/" + part
            if path not in made:
                made[path] = parent.addMenu(part.replace("&", "&&"))
            parent = made[path]
        result[category] = parent
    return result


class ExportThread(QThread):
    progress = Signal(int, int)
    done = Signal(str)
    failed = Signal(str)

    def __init__(self, project, effects, args, audio=True, span=None, at=None):
        super().__init__()
        # a private copy, so editing can never change a running export
        self.project = project.clone()
        self.renderer, self.args, self.audio = Renderer(effects), args, audio
        self.span, self.at = span, at          # at: export only the picture at this time
        self.stop = False

    def run(self):
        try:
            if self.at is not None:
                path, fmt, quality, percent = self.args
                out = exporter.export_image(self.project, self.renderer, path, fmt, self.at, quality, percent)
                self.progress.emit(1, 1)
            else:
                out = exporter.export(self.project, self.renderer, *self.args,
                                      progress=self.progress.emit, cancelled=lambda: self.stop,
                                      audio=self.audio, span=self.span)
            self.done.emit(str(out))
        except exporter.Cancelled:
            self.done.emit("")
        except Exception as e:
            self.failed.emit(str(e))
        finally:
            gpus.release()          # this thread's share of the graphics card


EXPORTS = {"video": "export", "sequence": "export_sequence", "image": "export_image"}
ASSETS = Path(__file__).resolve().parent.parent / "assets"


def app_icon():
    return QIcon(str(ASSETS / "icon.ico"))


class Page(QWidget):
    """Central page that can show the theme's window image."""

    def paintEvent(self, _):
        themes.paint_background(QPainter(self), self.rect(), "window")


class MainWindow(QMainWindow):
    def __init__(self, effects_dir=EFFECTS_DIR, data_dir=DATA_DIR):
        super().__init__()
        self.effects_dir = Path(effects_dir)
        self.settings = Settings(data_dir)
        self.updating, self.leaving = Updating(self), False
        color_picker.configure(self.settings)
        themes.set_folder(data_dir, self.settings["extra_themes"])
        handles.set_opacity(self.settings["handle_opacity"])
        themes.apply(QApplication.instance(), themes.load(self.settings["theme"]),
                     self.settings["text_size"])
        self.keys, key_warnings = hotkeys.resolve(self.scheme())
        if self.settings.warning:
            key_warnings.insert(0, self.settings.warning)
        effects, errors = discover(self.effect_folders(), _loading_effects)
        self._loaded_folders = self.effect_folders()
        splash.report(0.8, "Building the window")
        self.transitions, transition_errors = transition_plugins.discover()
        errors += transition_errors
        self.mode = "effects"
        self.clipboard = None
        self._sound = (None, None)         # (signature, wav file) of the preview sound
        self._sound_dir = None
        self.doc = Document(effects)
        self.renderer = Renderer(effects)
        self.canvas = Canvas(self.doc, self.renderer)
        self.canvas.overlay = EffectHandles(self.canvas, self.doc)
        self.layers = LayerPanel(self.doc)
        self.props = PropertyPanel(self.doc, self.canvas)
        self.sheet = DopeSheet(self.doc)
        self.curve = CurveEditor(self.doc)
        self.audio = AudioPlayer(self)

        top = QSplitter(Qt.Horizontal)
        for w in (self.layers, self.canvas, self.props):
            top.addWidget(w)
        top.setStretchFactor(1, 1)
        top.setSizes([240, 690, 340])
        scroll = QScrollArea()
        scroll.setFrameShape(QScrollArea.NoFrame)
        scroll.setWidget(self.sheet)
        scroll.setWidgetResizable(True)
        scroll.setHorizontalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        scroll.setVerticalScrollBarPolicy(Qt.ScrollBarAlwaysOn)
        bottom = QSplitter(Qt.Vertical)
        bottom.addWidget(scroll)
        lower = QWidget()
        column = QVBoxLayout(lower)
        column.setContentsMargins(0, 0, 0, 0)
        column.setSpacing(0)
        column.addWidget(self.curve)
        self.hbar = QScrollBar(Qt.Horizontal)
        self.hbar.valueChanged.connect(self.scrolled)
        column.addWidget(self.hbar)
        bottom.addWidget(lower)
        bottom.setSizes([220, 180])
        main = QSplitter(Qt.Vertical)
        main.addWidget(top)
        main.addWidget(bottom)
        main.setStretchFactor(0, 1)
        main.setSizes([500, 400])
        self.effects_page = Page()
        page = QVBoxLayout(self.effects_page)
        page.setContentsMargins(4, 4, 4, 4)
        page.addWidget(main)
        self.editor = EditorPage(self)
        self.pages = QStackedWidget()
        self.pages.addWidget(self.effects_page)
        self.pages.addWidget(self.editor)
        self.setCentralWidget(self.pages)
        for view in (self.sheet, self.curve):
            view.setFocusPolicy(Qt.ClickFocus)

        self.timer = QTimer(self, interval=15)
        self.timer.timeout.connect(self.tick)
        self.clock = QElapsedTimer()
        self.play_from = 0.0
        self.export_thread = None

        self.actions_by_id = {}
        self.area = "other"            # the part of the window last clicked: decides Delete
        self._ticking = False
        self.doc.time_changed.connect(self.on_time_changed)
        QApplication.instance().installEventFilter(self)
        self._build_actions()
        self._build_effect_menu()
        self._build_help_menu()
        self.build_favorites()
        self._build_mode_buttons()
        self.layers.add_menu_builder = self.fill_add_menu
        self.doc.changed.connect(self.update_scrollbar)
        self.doc.structure.connect(self.update_scrollbar)
        self.update_scrollbar()
        self.share_actions()
        self.canvas.file_dropped.connect(self.open_path)
        self.canvas.paint_toggled.connect(self.update_state)
        self.canvas.errors_changed.connect(
            lambda m: self.statusBar().showMessage(f"Effect error: {m}" if m else "", 0))
        self.doc.history_changed.connect(self.update_state)
        self.doc.structure.connect(self.update_state)
        self.update_state()
        self.resize(1360, 920)
        if errors:
            QTimer.singleShot(0, lambda: self.show_plugin_errors(errors))
        if key_warnings:
            QTimer.singleShot(0, lambda: self.show_key_warnings(key_warnings))

    # -- the two tabs -------------------------------------------------------------
    def share_actions(self):
        for view in (self.sheet, self.curve, self.layers, self.editor.sheet, self.editor.curve):
            view.menu_actions = self.actions_by_id

    def _build_mode_buttons(self):
        holder = QWidget(self.menuBar())
        row = QHBoxLayout(holder)
        row.setContentsMargins(0, 0, 6, 0)
        row.setSpacing(2)
        group = QButtonGroup(holder)
        self.update_button = QToolButton()           # shown when a newer release exists
        self.update_button.setFocusPolicy(Qt.NoFocus)
        self.update_button.setStyleSheet("QToolButton { font-weight: bold; border: 1px solid palette(highlight); "
                                         "background: transparent; padding: 3px 10px; }")
        self.update_button.clicked.connect(lambda _=False: self.updating.update())
        self.update_button.hide()
        row.addWidget(self.update_button)
        row.addSpacing(8)
        self.mode_buttons = {}
        for mode, text in (("edit", "Video editing"), ("effects", "Post processing")):
            button = QToolButton()
            button.setText(text)
            button.setCheckable(True)
            button.setFocusPolicy(Qt.NoFocus)
            button.clicked.connect(lambda _=False, m=mode: self.set_mode(m))
            group.addButton(button)
            row.addWidget(button)
            self.mode_buttons[mode] = button
        self.mode_buttons[self.mode].setChecked(True)
        self.menuBar().setCornerWidget(holder, Qt.TopRightCorner)

    def set_mode(self, mode):
        self.doc.end_interaction()
        if mode == "edit" and self.canvas.painting and self.props.paint:
            self.props.paint.setChecked(False)
        self.mode = mode
        self.area = "other"
        self.mode_buttons[mode].setChecked(True)
        self.pages.setCurrentWidget(self.editor if mode == "edit" else self.effects_page)
        self.doc.changed.emit()
        self.update_state()
        if mode == "edit":
            self.editor.refresh()

    def key_doc(self):
        """Whose keyframes the keyframe commands act on."""
        return self.editor.clip_doc if self.mode == "edit" else self.doc

    def new_project(self):
        if not self.confirm_discard():
            return
        dialog = ProjectDialog(self, self.settings)
        if dialog.exec():
            sound.forget()
            analysis.forget()
            v = dialog.values()
            self.set_project(Project.new(v["width"], v["height"], v["fps"], v["background"],
                                         self.transitions))
            self.set_mode("edit")

    def new_color_video(self):
        """A video of one flat color, opened in post processing, ready for effects."""
        if not self.confirm_discard():
            return
        dialog = ProjectDialog(self, self.settings, solid=True)
        if dialog.exec():
            sound.forget()
            analysis.forget()
            v = dialog.values()
            project = Project.new(v["width"], v["height"], v["fps"], v["background"], self.transitions)
            project.timeline.place(solid_clip(v["background"], dialog.length.value()))
            project.sync_duration()
            self.set_project(project)
            self.set_mode("effects")

    def set_project(self, project, path=None):
        self.stop()
        doc = self.doc
        doc.project, doc.path, doc.time = project, path, 0.0
        doc.view_start, doc.view_length, doc.mark, doc.clip_sel = 0.0, None, None, []
        self.audio.forget()
        self._sound = (None, None)
        self.editor.timeline.peaks.clear()
        doc.reset_history()
        self.canvas.fit()
        self.editor.canvas.fit()
        doc.select(0 if project.layers else -1)
        doc.time_changed.emit()
        self.editor.timeline.vscroll = 0
        self.editor.timeline.fit()
        self.update_state()

    @property
    def playing(self):
        return self.timer.isActive()

    # -- settings ----------------------------------------------------------------
    def scheme(self):
        return self.settings["hotkey_schemes"].get(self.settings["hotkey_scheme"], {})

    def effect_folders(self):
        extra = self.settings["extra_effects"]
        return [self.effects_dir] + ([Path(extra)] if extra else [])

    def apply_settings(self):
        try:
            self.settings.save()
        except OSError as e:
            QMessageBox.warning(self, "Settings", f"Could not save: {e}")
        themes.set_folder(self.settings.folder, self.settings["extra_themes"])
        handles.set_opacity(self.settings["handle_opacity"])
        if self.effect_folders() != self._loaded_folders:
            self.reload_effects()
        themes.apply(QApplication.instance(), themes.load(self.settings["theme"]),
                     self.settings["text_size"])
        self.keys, warnings = hotkeys.resolve(self.scheme())
        for action_id, a in self.actions_by_id.items():
            a.setShortcuts([QKeySequence(k) for k in self.keys.get(action_id, [])])
        self.build_favorites()
        self.update_state()
        self.sheet.on_change()
        self.editor.sheet.on_change()
        self.editor.panel.rebuild()
        self.doc.select(self.doc.layer_index, self.doc.selected)
        for w in self.findChildren(QWidget):
            w.update()
        if self.doc.project.source is not None:
            self.canvas.refresh()
            self.editor.canvas.refresh()
        if warnings:
            self.show_key_warnings(warnings)

    def open_settings(self):
        self.stop()
        SettingsDialog(self).exec()

    def action_names(self):
        names = {}
        prefixes = {"both_": "Curve, both sides: ", "left_": "Curve, left side: ",
                    "right_": "Curve, right side: ", "effect.": "Add effect: "}
        for action_id, a in self.actions_by_id.items():
            head = next((v for k, v in prefixes.items() if action_id.startswith(k)), "")
            names[action_id] = head + a.text().replace("&&", "and").replace("&", "").rstrip("…")
        return names

    # -- favourites in the toolbar -----------------------------------------------
    def build_favorites(self):
        bar = self.toolbar
        for a in getattr(self, "favorite_actions", []):
            bar.removeAction(a)
        self.favorite_actions = []
        for group in self.settings["favorites"]:
            effects = [self.actions_by_id.get(f"effect.{e}") for e in group.get("effects", [])]
            effects = [a for a in effects if a]
            if not effects:
                continue
            if not group.get("group"):
                bar.addActions(effects)
                self.favorite_actions += effects
                continue
            self.favorite_actions.append(self._menu_button(group["group"], effects))
        self.favorite_actions.append(self._menu_button("All effects", None))
        self.update_state()

    def _menu_button(self, text, actions):
        tool = QToolButton()
        tool.setText(f"{text} ▾")
        menu = QMenu(tool)
        if actions is None:
            self.fill_add_menu(menu)
        else:
            menu.addActions(actions)
        tool.setMenu(menu)
        tool.setPopupMode(QToolButton.InstantPopup)
        return self.toolbar.addWidget(tool)

    def fill_add_menu(self, menu):
        find = self.actions_by_id.get("find_effect")
        if find is not None:
            menu.addAction(find)
            menu.addSeparator()
        categories = category_menus(menu, {e.category for e in self.doc.effects.values()})
        for effect in sorted(self.doc.effects.values(), key=lambda e: e.name.lower()):
            categories[effect.category].addAction(self.actions_by_id[f"effect.{effect.id}"])

    def find_effect(self):
        if self.doc.project.source is None or self.mode == "edit":
            return
        dialog = EffectSearch(self, self.doc.effects.values(), effect_icon)
        if dialog.exec() and dialog.chosen:
            self.add_effect(dialog.chosen)

    # -- view ----------------------------------------------------------------------
    def update_scrollbar(self):
        total = self.doc.project.duration
        start, length = self.doc.view()
        self.hbar.blockSignals(True)
        self.hbar.setRange(0, max(0, int((total - length) * 1000)))
        self.hbar.setPageStep(max(1, int(length * 1000)))
        self.hbar.setValue(int(start * 1000))
        self.hbar.setVisible(length < total - 1e-9)
        self.hbar.blockSignals(False)

    def scrolled(self, value):
        self.doc.view_start = value / 1000
        self.doc.changed.emit()

    def clear_mark(self):
        for doc in (self.editor.clip_doc, self.doc):
            doc.mark = None
            doc.changed.emit()

    def zoom_timeline(self, factor):
        if self.mode == "edit":
            self.editor.timeline.zoom(factor)
        else:
            self.doc.zoom(factor)

    def show_all(self):
        if self.mode == "edit":
            self.editor.timeline.fit()
        else:
            self.doc.zoom_fit()

    def generate_curve(self):
        doc = self.key_doc()
        if not doc.params():
            self.statusBar().showMessage("Select a property first", 4000)
            return
        start, end = doc.mark or (0, doc.project.duration)
        dialog = CurveDialog(self, start, end, keyops.SHAPES)
        if dialog.exec() == QDialog.Accepted:
            keyops.generate(doc, *dialog.values())

    def eventFilter(self, obj, event):
        if event.type() == QEvent.MouseButtonPress and isinstance(obj, QWidget):
            for area, parts in (("effects", (self.layers,)),
                                ("keys", (self.sheet, self.curve, self.editor.sheet, self.editor.curve)),
                                ("other", (self.canvas, self.props, self.editor.canvas,
                                           self.editor.panel, self.editor.timeline))):
                if any(obj is part or part.isAncestorOf(obj) for part in parts):
                    self.area = area
        return False

    def delete_in_area(self):
        """Delete removes effects in the effect list, and keyframes anywhere else."""
        if self.mode == "edit":
            if self.area == "keys" and self.editor.clip_doc.keys:
                keyops.delete(self.editor.clip_doc)
            elif self.area != "keys":
                self.editor.delete()
        elif self.area == "effects":
            self.layers.remove()
        else:
            keyops.delete(self.doc)

    def duplicate(self):
        if self.mode == "edit":
            self.editor.duplicate()
        else:
            self.layers.duplicate()

    # -- menus and shortcuts ---------------------------------------------------
    def _build_export_button(self):
        """One button in the ribbon: it repeats the last kind of export; the arrow offers the others."""
        button = self.export_button = QToolButton()
        button.setPopupMode(QToolButton.MenuButtonPopup)
        button.setToolButtonStyle(Qt.ToolButtonTextOnly)
        menu = QMenu(button)
        menu.addActions([self.actions_by_id[i] for i in EXPORTS.values()])
        button.setMenu(menu)
        button.clicked.connect(lambda _=False: self.export_dialog(self.last_export()))
        self.toolbar.addWidget(button)
        self.show_last_export()

    def last_export(self):
        kind = self.settings["last_export"]
        return kind if kind in EXPORTS else "video"

    def show_last_export(self):
        action = self.actions_by_id[EXPORTS[self.last_export()]]
        self.export_button.setText(action.text())
        keys = action.shortcut().toString(QKeySequence.NativeText)
        self.export_button.setToolTip(action.text().rstrip("…") + (f" ({keys})" if keys else "")
                                      + "\nThe arrow has the other kinds of export.")

    def action(self, menu, action_id, text, fn, toolbar=False):
        a = QAction(text, self)
        a.setShortcuts([QKeySequence(k) for k in self.keys.get(action_id, [])])
        a.triggered.connect(lambda _=False: fn())
        menu.addAction(a)
        if toolbar:
            self.toolbar.addAction(a)
        self.actions_by_id[action_id] = a
        return a

    def _build_actions(self):
        doc, act = self.doc, self.action
        self.toolbar = self.addToolBar("Main")
        self.toolbar.setMovable(False)
        self.toolbar.setToolButtonStyle(Qt.ToolButtonTextBesideIcon)
        self.setWindowIcon(app_icon())
        badge = QLabel()
        badge.setPixmap(app_icon().pixmap(24, 24))
        badge.setContentsMargins(4, 0, 6, 0)
        badge.setToolTip("Rubedo")
        self.toolbar.addWidget(badge)
        bar = self.menuBar()
        f = bar.addMenu("&File")
        act(f, "new", "New project…", self.new_project, True)
        act(f, "new_color", "New color video…", self.new_color_video)
        act(f, "open", "Open…", self.open_dialog, True)
        self.recent_menu = f.addMenu("Open recent")
        self.recent_menu.setToolTipsVisible(True)
        self.recent_menu.aboutToShow.connect(self.fill_recent)
        act(f, "save", "Save project", self.save, True)
        act(f, "save_as", "Save project as…", lambda: self.save(True))
        self.toolbar.addSeparator()                 # the export group
        f.addSeparator()
        act(f, "export", "Export video…", self.export_dialog)
        act(f, "export_sequence", "Export image sequence…", lambda: self.export_dialog("sequence"))
        act(f, "export_image", "Export image…", lambda: self.export_dialog("image"))
        self._build_export_button()
        f.addSeparator()
        self.toolbar.addSeparator()
        act(f, "settings", "Settings…", self.open_settings, True)
        f.addSeparator()
        act(f, "quit", "Quit", self.close)
        self.toolbar.addSeparator()
        e = bar.addMenu("&Edit")
        act(e, "undo", "Undo", lambda: doc.step_history(-1), True)
        act(e, "redo", "Redo", lambda: doc.step_history(1), True)
        act(e, "delete", "Delete (effects or keyframes)", self.delete_in_area)
        e.addSeparator()
        act(e, "cut", "Cut", lambda: commands.cut(self))
        act(e, "copy", "Copy", lambda: commands.copy_selection(self))
        act(e, "paste", "Paste", lambda: commands.paste(self))

        k = bar.addMenu("&Keyframes")
        act(k, "add_keyframe", "Add keyframe for selected properties",
            self.add_keyframe)
        act(k, "delete_keyframes", "Delete selected keyframes", lambda: keyops.delete(self.key_doc()))
        act(k, "select_all_keyframes", "Select all keyframes", self.select_all_keys)
        act(k, "previous_keyframe", "Previous keyframe", lambda: keyops.jump(self.key_doc(), -1))
        act(k, "next_keyframe", "Next keyframe", lambda: keyops.jump(self.key_doc(), 1))
        k.addSeparator()
        for prefix, title, sides in (("both", "Curve: both sides", ("left", "right")),
                                     ("left", "Curve: left side", ("left",)),
                                     ("right", "Curve: right side", ("right",))):
            sub = k.addMenu(title)
            for mode, name in (("smooth", "Smooth"), ("linear", "Linear"),
                               ("hold", "Hold (step)"), ("free", "Free (drag handles)")):
                act(sub, f"{prefix}_{mode}", name,
                    lambda mode=mode, sides=sides: keyops.set_mode(self.key_doc(), mode, sides))

        ed = self.editor
        t = bar.addMenu("&Timeline")
        self.edit_actions = [
            act(t, "add_media", "Add media…", ed.add_dialog, True),
            act(t, "add_text", "Add text", ed.add_text, True),
            act(t, "split", "Split at playhead", ed.split, True),
            act(t, "join", "Join clips", ed.join, True),
            act(t, "unjoin", "Take joined clip apart", ed.unjoin),
            act(t, "import_lyrics", "Import lyrics…", ed.import_lyrics, True),
            act(t, "project_settings", "Project settings…", ed.project_settings, True)]
        self.edit_actions += [
            act(t, "trim_start", "Cut off the start at the playhead",
                lambda: commands.trim_to_playhead(self, "start")),
            act(t, "trim_end", "Cut off the end at the playhead",
                lambda: commands.trim_to_playhead(self, "end")),
            act(t, "ripple_delete", "Delete and close the gap", lambda: commands.ripple_delete(self)),
            act(t, "nudge_left", "Move clip one frame earlier", lambda: commands.nudge(self, -1)),
            act(t, "nudge_right", "Move clip one frame later", lambda: commands.nudge(self, 1))]
        t.addSeparator()
        for kind, name in (("video", "Add video track"), ("audio", "Add audio track"),
                           ("lyrics", "Add lyrics track")):
            a = QAction(name, self)
            a.triggered.connect(lambda _=False, k=kind: ed.add_track(k))
            t.addAction(a)
            self.edit_actions.append(a)

        m = bar.addMenu("&Mask")
        self.a_paint = act(m, "paint_mask", "Paint mask", self.toggle_paint, True)
        self.a_paint.setCheckable(True)
        act(m, "eraser", "Eraser on/off", self.toggle_eraser)
        act(m, "smaller_brush", "Smaller brush", lambda: self.brush(1 / 1.2))
        act(m, "larger_brush", "Larger brush", lambda: self.brush(1.2))
        act(m, "mask_keyframe", "Add mask keyframe", self.add_mask_key)

        v = bar.addMenu("&View")
        act(v, "toggle_handles", "Show/hide handles on the picture",
            lambda: commands.toggle_handles(self))
        act(v, "fit_view", "Fit picture", self.canvas.fit)
        act(v, "zoom_in", "Zoom into timeline", lambda: self.zoom_timeline(1.5))
        act(v, "zoom_out", "Zoom out of timeline", lambda: self.zoom_timeline(1 / 1.5))
        act(v, "zoom_fit", "Show whole timeline", self.show_all)
        act(v, "edit_mode", "Video editing", lambda: self.set_mode("edit"))
        act(v, "effects_mode", "Post processing", lambda: self.set_mode("effects"))
        act(k, "loop_mark", "Loop the marked section", lambda: keyops.loop_mark(self.key_doc(), "properties"))
        act(k, "clear_mark", "Clear the marked section", self.clear_mark)
        act(k, "mark_in", "Mark section start at playhead", lambda: commands.mark(self, "in"))
        act(k, "mark_out", "Mark section end at playhead", lambda: commands.mark(self, "out"))
        act(k, "generate_curve", "Generate curve…", self.generate_curve)
        self.toolbar.addSeparator()
        p = bar.addMenu("&Playback")
        self.a_play = act(p, "play", "Play", self.toggle_play, True)
        act(p, "previous_frame", "Previous frame", lambda: self.step_frame(-1))
        act(p, "next_frame", "Next frame", lambda: self.step_frame(1))
        act(p, "go_to_start", "Go to start", lambda: doc.set_time(0))
        act(p, "go_to_end", "Go to end", lambda: doc.set_time(doc.project.duration))
        self.toolbar.addSeparator()

    def _build_effect_menu(self):
        menu = QMenu("E&ffects", self)
        help_menu = getattr(self, "help_menu", None)
        if help_menu:                            # rebuilt after a reload: stays in front of Help
            self.menuBar().insertMenu(help_menu.menuAction(), menu)
        else:
            self.menuBar().addMenu(menu)
        self.effect_menu = menu
        if getattr(self, "find_action", None) is None:
            self.find_action = self.action(menu, "find_effect", "Find effect…", self.find_effect)
        else:
            menu.addAction(self.find_action)
        menu.addSeparator()
        self.effect_actions = []
        categories = category_menus(menu, {e.category for e in self.doc.effects.values()})
        for effect in sorted(self.doc.effects.values(), key=lambda e: e.name.lower()):
            sub = categories[effect.category]
            a = self.action(sub, f"effect.{effect.id}", effect.name.replace("&", "&&"),
                            lambda e=effect: self.add_effect(e.id))
            a.setToolTip(effect.description or effect.name)
            a.setIcon(effect_icon(effect.icon))
            self.effect_actions.append(a)
        menu.addSeparator()
        old = getattr(self, "layer_actions", [])
        if old:
            for a in old:
                menu.addAction(a)
        else:
            self.layer_actions = [
                self.action(menu, "rename_effect", "Rename", self.layers.rename),
                self.action(menu, "duplicate_effect", "Duplicate", self.duplicate),
                self.action(menu, "remove_effect", "Remove", self.layers.remove),
                self.action(menu, "move_effect_up", "Move up", lambda: self.layers.move(-1)),
                self.action(menu, "move_effect_down", "Move down", lambda: self.layers.move(1)),
                self.action(menu, "toggle_effect", "Turn on/off", lambda: commands.toggle_effect(self))]
        menu.addSeparator()
        for action_id, text, fn in (
                ("open_effects_folder", "Open effects folders", self.open_effects_folder),
                ("reload_effects", "Reload effects and transitions", self.reload_effects)):
            existing = self.actions_by_id.get(action_id)
            if existing:
                menu.addAction(existing)
            else:
                self.action(menu, action_id, text, fn)

    def _build_help_menu(self):
        self.help_menu = self.menuBar().addMenu("&Help")
        self.a_update = self.help_menu.addAction("Update…", lambda: self.updating.update())
        self.a_update.setVisible(False)
        self.help_menu.addAction("Check for updates", lambda: self.updating.check())
        self.help_menu.addSeparator()
        self.help_menu.addAction("About Rubedo", self.about)

    def show_update(self, version):
        """The notice next to the tab buttons and in Help; "" takes it away."""
        for thing in (self.update_button, self.a_update):
            thing.setText(f"Update to v{version}…")
            thing.setVisible(bool(version))
        self.update_button.setToolTip(f"Version {version} is available" if version else "")
        holder = self.update_button.parentWidget()
        holder.adjustSize()
        self.menuBar().setCornerWidget(holder, Qt.TopRightCorner)
        holder.show()

    def about(self):
        AboutDialog(self).exec()

    def open_effects_folder(self):
        for folder in self.effect_folders():
            if folder.is_dir():
                QDesktopServices.openUrl(QUrl.fromLocalFile(str(folder)))

    def show_key_warnings(self, warnings):
        QMessageBox.warning(self, "Settings", "\n".join(warnings))

    def reload_effects(self):
        effects, errors = discover(self.effect_folders())
        self._loaded_folders = self.effect_folders()
        for a in self.effect_actions:
            self.toolbar.removeAction(a)
            self.actions_by_id = {k: v for k, v in self.actions_by_id.items() if v is not a}
            a.setShortcuts([])
            a.deleteLater()
        self.menuBar().removeAction(self.effect_menu.menuAction())
        found, more = transition_plugins.discover()
        self.transitions.clear()          # shared with the editor and the compositor
        self.transitions.update(found)
        errors += more
        self.editor.panel.rebuild()
        self.doc.effects = self.renderer.effects = effects
        self._build_effect_menu()
        self.build_favorites()
        self.share_actions()
        self.doc.select(self.doc.layer_index, self.doc.selected)
        self.update_state()
        if errors:
            self.show_plugin_errors(errors)
        else:
            self.statusBar().showMessage(f"Loaded {len(effects)} effects", 3000)

    def show_plugin_errors(self, errors):
        QMessageBox.warning(self, "Some effects could not be loaded", "\n".join(errors))

    def update_state(self):
        has = self.doc.project.source is not None
        editing = self.mode == "edit"
        for i in ("save", "save_as", "play", *EXPORTS.values()):
            self.actions_by_id[i].setEnabled(has)
        self.export_button.setEnabled(has)
        if not hasattr(self, "a_paint"):
            return
        for a in [*self.effect_actions, self.find_action]:
            a.setEnabled(has and not editing)
        for i in ("rename_effect", "remove_effect", "move_effect_up", "move_effect_down", "toggle_effect", "eraser",
                  "smaller_brush", "larger_brush", "mask_keyframe", "fit_view"):
            self.actions_by_id[i].setEnabled(not editing)
        for a in self.edit_actions:
            a.setEnabled(editing)
            a.setVisible(editing)
        self.a_paint.setVisible(not editing)
        for a in getattr(self, "favorite_actions", []):
            a.setVisible(not editing)
        self.a_paint.setEnabled(not editing and self.doc.effect is not None)
        self.a_paint.setChecked(self.canvas.painting)
        self.actions_by_id["undo"].setEnabled(self.doc.can_undo)
        self.actions_by_id["redo"].setEnabled(self.doc.can_redo)
        name = Path(self.doc.path).name if self.doc.path else "Untitled"
        self.setWindowTitle(f"{name}{' *' if self.doc.dirty else ''} - Rubedo v{VERSION}")

    # -- actions -----------------------------------------------------------
    def add_effect(self, effect_id):
        doc = self.doc
        if doc.project.source is None or self.mode == "edit":
            return
        effect = doc.effects[effect_id]
        count = sum(l.effect_id == effect_id for l in doc.project.layers)
        name = f"{effect.name} {count + 1}" if count else effect.name
        layer = Layer(effect_id, name, doc.project.duration)
        for param in effect.params:
            layer.track(param)
        doc.project.layers.append(layer)
        doc.param_ids, doc.keys = ["strength"], []
        doc.select(len(doc.project.layers) - 1)
        doc.commit()
        if effect.audio and not sound.audible(doc.project.timeline):
            self.statusBar().showMessage(
                f"{effect.name} moves with sound. Until you add music in the Video editing tab, "
                "it follows a demo beat.", 9000)
        elif any(q.id in ("start", "hit", "every", "duration", "begin", "first", "lock", "draw") for q in effect.params):
            self.statusBar().showMessage(
                f"{effect.name} plays over time: press Space or drag the playhead to watch it.", 6000)

    def add_keyframe(self):
        self.area = "keys"
        keyops.add_at_playhead(self.key_doc())

    def select_all_keys(self):
        self.area = "keys"
        doc = self.key_doc()
        doc.keys = keyops.all_keys(doc)
        doc.changed.emit()

    def add_mask_key(self):
        if self.props.paint:
            self.area = "keys"
            self.props.add_mask_key()

    def toggle_paint(self):
        if self.props.paint:
            self.props.paint.setChecked(not self.canvas.painting)
        self.update_state()

    def toggle_eraser(self):
        if self.props.paint:
            self.props.erase.toggle()

    def brush(self, factor):
        self.canvas.radius = max(2.0, min(1000.0, self.canvas.radius * factor))
        self.canvas.brush_changed.emit()
        self.canvas.update()

    def preview_loop(self):
        """The marked part that playback goes around in, or None. Only the preview uses it."""
        span, clips = self.doc.mark, self.editor.clip_doc
        if not span and self.mode == "edit" and clips.mark and clips.clip:
            span = tuple(clips.clip.start + t for t in clips.mark)
        if not span:
            return None
        a, b = max(0.0, span[0]), min(self.doc.project.duration, span[1])
        return (a, b) if b - a >= 1 / self.doc.project.fps - 1e-6 else None

    def toggle_play(self):
        if self.timer.isActive():
            self.stop()
        elif self.doc.project.source is not None:
            frame, loop = 1 / self.doc.project.fps, self.preview_loop()
            if loop and not loop[0] <= self.doc.time < loop[1] - frame:
                self.doc.set_time(loop[0])
            elif not loop and self.doc.time >= self.doc.project.duration - frame:
                self.doc.set_time(0)
            if loop:
                self.statusBar().showMessage(
                    "Playing the marked part. Right-click the time ruler to stop looping it.", 5000)
            path = self.audio_source()       # may take a moment the first time
            self.play_from = self.doc.time
            self.clock.start()
            self.timer.start()
            self.a_play.setText("Pause")
            self.audio.play(path, self.doc.time)

    def stop(self):
        self.timer.stop()
        self.audio.stop()
        self.a_play.setText("Play")

    def tick(self):
        if self.doc.scrubbing:          # the user is holding the playhead
            self.audio.stop()
            self.on_time_changed()
            return
        duration, loop = self.doc.project.duration, self.preview_loop()
        t = self.play_from + self.clock.elapsed() / 1000
        wrapped = False
        if loop and self.play_from < loop[1] <= t:       # a jump past the part plays on from there
            t, wrapped = loop[0] + (t - loop[1]) % (loop[1] - loop[0]), True
        elif t >= duration:
            t, wrapped = t % duration, True
        if wrapped:
            self.play_from = t
            self.clock.restart()
        self._ticking = True
        self.doc.set_time(t)
        self._ticking = False
        if wrapped:
            self.audio.play(self.audio.path, self.doc.time)
        self.audio.sync(self.doc.time)

    def on_time_changed(self):
        """A jump by the user while playing: carry on from there."""
        if not self._ticking and self.timer.isActive():
            self.play_from = self.doc.time
            self.clock.restart()

    def audio_source(self):
        """A wav of the timeline's sound, mixed again only when something audible changed."""
        project = self.doc.project
        if project.timeline is None:
            return None
        signature = sound.signature(project.timeline, project.duration)
        if signature != self._sound[0]:
            self.audio.forget()
            path = None
            try:
                mixed = run_busy(self, "Preparing the sound…", project.sound)
                if mixed is not None:
                    if self._sound_dir is None:
                        self._sound_dir = tempfile.mkdtemp(prefix="rubedo-")
                    path = str(Path(self._sound_dir) / f"preview{abs(hash(signature))}.wav")
                    sound.write_wav(path, mixed)
            except (OSError, MemoryError) as e:
                self.statusBar().showMessage(f"No sound in the preview: {e}", 6000)
            self._sound = (signature, path)
        return self._sound[1]

    def step_frame(self, d):
        self.stop()
        self.doc.set_time(self.doc.time + d / self.doc.project.fps)

    def confirm_discard(self):
        if not self.doc.dirty:
            return True
        r = QMessageBox.question(self, "Unsaved changes", "Save your changes first?",
                                 QMessageBox.Save | QMessageBox.Discard | QMessageBox.Cancel)
        if r == QMessageBox.Save:
            return self.save()
        return r == QMessageBox.Discard

    def open_dialog(self):
        media = " ".join(f"*{e}" for e in IMAGE_EXT + VIDEO_EXT + AUDIO_EXT)
        path, _ = QFileDialog.getOpenFileName(
            self, "Open", self.settings.folder_for("open"), f"Images, videos and projects (*.rubedo {media});;All files (*)")
        if path:
            self.open_path(path)

    def fill_recent(self):
        menu = self.recent_menu
        menu.clear()
        paths = self.settings.recent()
        for number, path in enumerate(paths, 1):
            name = Path(path).name.replace("&", "&&")
            key = f"&{number}" if number < 10 else str(number)
            a = menu.addAction(f"{key}  {name}")
            a.setToolTip(path)
            a.setStatusTip(path)
            a.triggered.connect(lambda _=False, p=path: self.open_recent(p))
        if paths:
            menu.addSeparator()
            menu.addAction("Clear this list").triggered.connect(lambda _=False: self.clear_recent())
        else:
            menu.addAction("Nothing yet" if self.settings["recent_count"] else
                           "Turned off in Settings").setEnabled(False)

    def open_recent(self, path):
        if not Path(path).is_file():
            QMessageBox.warning(self, "Open recent", f"This file is not there any more:\n{path}")
            self.settings["recent"] = [p for p in self.settings["recent"] if p != path]
            self.settings.save()
            return
        self.open_path(path)

    def clear_recent(self):
        self.settings["recent"] = []
        self.settings.save()

    def locate_video(self, missing):
        QMessageBox.information(self, "Video moved", f"Please locate the video:\n{missing}")
        return QFileDialog.getOpenFileName(self, "Locate video", self.settings.folder_for("open"),
                                           "All files (*)")[0]

    def open_path(self, path):
        """Opens a project, or starts one from a single picture, video or sound."""
        if not self.confirm_discard():
            return
        self.stop()
        sound.forget()
        analysis.forget()
        try:
            if path.lower().endswith(PROJECT_EXTS):
                project = Project.load(path, self.locate_video, self.transitions)
                saved_path = path
            else:
                project, saved_path = Project.from_media(path, self.transitions), None
        except Exception as e:
            QMessageBox.critical(self, "Could not open", f"{path}\n\n{e}")
            return
        self.set_project(project, saved_path)
        self.settings.used("open", path)
        self.settings.add_recent(path)

    def save(self, ask=False):
        if self.doc.project.source is None:
            return False
        path = self.doc.path
        if ask or not path:
            path, _ = QFileDialog.getSaveFileName(
                self, "Save project", path or self.settings.folder_for("save", "project.rubedo"),
                                                  "Rubedo project (*.rubedo)")
            if not path:
                return False
            if not path.lower().endswith(PROJECT_EXTS):
                path += ".rubedo"
        try:
            self.doc.project.save(path)
        except Exception as e:
            QMessageBox.critical(self, "Could not save", str(e))
            return False
        self.doc.path = path
        self.doc.mark_saved()
        self.settings.used("save", path)
        self.settings.add_recent(path)
        return True

    def export_dialog(self, kind="video"):
        if self.doc.project.source is None:
            return
        self.stop()
        timeline = self.doc.project.timeline
        has_sound = bool(timeline and sound.audible(timeline))
        dialog = ExportDialog(self, self.doc.project, self.canvas.renderer, kind, self.preview_loop(),
                              self.doc.time, has_sound, self.audio_source if has_sound else None,
                              self.audio)
        if dialog.exec() != QDialog.Accepted:
            return
        kind, fmt, ext = dialog.kind.currentData(), dialog.format.currentData(), dialog.extension()
        name = {"video": "animation", "sequence": "frames", "image": "picture"}[kind]
        path, _ = QFileDialog.getSaveFileName(
            self, "Export to", self.settings.folder_for("export", name + ext), f"*{ext}")
        if not path:
            return
        if not path.lower().endswith(ext):
            path += ext
        folder = Path(path).with_suffix("")
        if kind == "sequence" and folder.is_dir() and any(folder.iterdir()):
            QMessageBox.warning(self, "Folder not empty", f"Choose another name:\n{folder}")
            return
        self.settings["last_export"] = kind
        self.settings.used("export", path)          # saves the settings
        self.show_last_export()
        self.start_export(path, fmt, dialog.quality.currentText(), dialog.size.currentData(),
                          dialog.sound.isChecked(), dialog.span() if kind != "image" else None,
                          dialog.at() if kind == "image" else None)

    def start_export(self, path, fmt, quality, percent, audio=True, span=None, at=None):
        try:
            thread = ExportThread(self.doc.project, self.doc.effects,
                                  (path, fmt, quality, percent), audio, span, at)
        except Exception as e:
            QMessageBox.critical(self, "Export failed", str(e))
            return
        count = 1 if at is not None else len(exporter.frame_range(self.doc.project, span))
        bar = QProgressDialog("Rendering…", "Cancel", 0, count, self)
        bar.setWindowModality(Qt.ApplicationModal)
        bar.setMinimumDuration(0)
        bar.setAutoClose(False)
        bar.setAutoReset(False)
        bar.canceled.connect(lambda: setattr(thread, "stop", True))
        thread.progress.connect(lambda i, n: bar.setValue(i))

        def finish(message, error=False):
            thread.wait()
            bar.canceled.disconnect()
            bar.close()
            if error:
                QMessageBox.critical(self, "Export failed", message)
            elif message:
                self.statusBar().showMessage(f"Exported {message}", 10000)

        thread.done.connect(finish)
        thread.failed.connect(lambda m: finish(m, True))
        self.export_thread = thread
        bar.show()
        thread.start()

    def closeEvent(self, e):
        if self.leaving or self.confirm_discard():
            self.stop()
            if self.export_thread:
                self.export_thread.stop = True
                self.export_thread.wait()
            self.audio.forget()
            if self._sound_dir:
                shutil.rmtree(self._sound_dir, ignore_errors=True)
                self._sound_dir, self._sound = None, (None, None)
            for f in (self, self.props.guard, self.editor.panel.guard):
                QApplication.instance().removeEventFilter(f)
            e.accept()
        else:
            e.ignore()


def _loading_effects(done, total, name):
    splash.report(0.2 + 0.6 * done / max(1, total), f"Loading effect: {name}")


def run(argv):
    splash.report(0.1, "Starting")
    if sys.platform.startswith("win"):          # before any window exists
        import ctypes
        ctypes.windll.shell32.SetCurrentProcessExplicitAppUserModelID(APP_ID)
    app = QApplication(argv)
    app.setWindowIcon(app_icon())
    app.setStyle("Fusion")
    QImageReader.setAllocationLimit(1024)
    splash.report(0.2, "Loading effects")
    running = updates.mark_running(DATA_DIR)     # the updater waits while this is held
    window = MainWindow()
    association.first_start(window.settings)
    splash.report(0.95, "Opening")
    window.show()
    window.updating.start()
    if len(argv) > 1:
        window.open_path(argv[1])
    QTimer.singleShot(0, splash.done)          # once the window is on screen
    code = app.exec()
    if running:
        running.close()
    return code
