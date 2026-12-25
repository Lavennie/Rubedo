"""Main window: menus, toolbar, playback, files and export."""
from pathlib import Path

import numpy as np
from PySide6.QtCore import Qt, QTimer, QElapsedTimer, QThread, Signal, QUrl
from PySide6.QtGui import QAction, QKeySequence, QIcon, QImageReader, QImage, QPainter, QDesktopServices, QPalette, QColor
from PySide6.QtWidgets import (QApplication, QMainWindow, QSplitter, QFileDialog, QMessageBox,
                               QScrollArea, QDialog, QDialogButtonBox, QComboBox, QFormLayout,
                               QProgressDialog)

from .. import export as exporter
from ..model import Project, Layer
from ..plugins import discover
from ..render import Renderer
from .canvas import Canvas
from .document import Document
from .panels import LayerPanel, PropertyPanel
from .timeline import DopeSheet, CurveEditor

EFFECTS_DIR = Path(__file__).resolve().parents[2] / "effects"
IMAGE_TYPES = "Images (*.png *.jpg *.jpeg *.bmp *.webp *.tif *.tiff)"


def read_image(path):
    """Loads any common image as RGB, honouring camera rotation. Transparency becomes black."""
    reader = QImageReader(str(path))
    reader.setAutoTransform(True)
    image = reader.read()
    if image.isNull():
        raise ValueError(reader.errorString())
    flat = QImage(image.size(), QImage.Format_RGB888)
    flat.fill(Qt.black)
    painter = QPainter(flat)
    painter.drawImage(0, 0, image)
    painter.end()
    data = np.frombuffer(flat.constBits(), np.uint8).reshape(flat.height(), flat.bytesPerLine())
    return data[:, :flat.width() * 3].reshape(flat.height(), flat.width(), 3).copy()


class ExportThread(QThread):
    progress = Signal(int, int)
    done = Signal(str)
    failed = Signal(str)

    def __init__(self, project, effects, args):
        super().__init__()
        # a private copy, so editing can never change a running export
        self.project = Project()
        self.project.image = project.image
        self.project.restore(project.snapshot())
        self.renderer, self.args = Renderer(effects), args
        self.stop = False

    def run(self):
        try:
            out = exporter.export(self.project, self.renderer, *self.args,
                                  progress=self.progress.emit, cancelled=lambda: self.stop)
            self.done.emit(str(out))
        except exporter.Cancelled:
            self.done.emit("")
        except Exception as e:
            self.failed.emit(str(e))


class MainWindow(QMainWindow):
    def __init__(self, effects_dir=EFFECTS_DIR):
        super().__init__()
        self.effects_dir = Path(effects_dir)
        effects, errors = discover(self.effects_dir)
        self.doc = Document(effects)
        self.renderer = Renderer(effects)
        self.canvas = Canvas(self.doc, self.renderer)
        self.layers = LayerPanel(self.doc)
        self.props = PropertyPanel(self.doc, self.canvas)
        self.sheet = DopeSheet(self.doc)
        self.curve = CurveEditor(self.doc)

        top = QSplitter(Qt.Horizontal)
        for w in (self.layers, self.canvas, self.props):
            top.addWidget(w)
        top.setStretchFactor(1, 1)
        top.setSizes([230, 700, 330])
        scroll = QScrollArea()
        scroll.setFrameShape(QScrollArea.NoFrame)
        scroll.setWidget(self.sheet)
        scroll.setWidgetResizable(True)
        scroll.setHorizontalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        scroll.setVerticalScrollBarPolicy(Qt.ScrollBarAlwaysOn)
        bottom = QSplitter(Qt.Vertical)
        bottom.addWidget(scroll)
        bottom.addWidget(self.curve)
        bottom.setSizes([200, 150])
        main = QSplitter(Qt.Vertical)
        main.addWidget(top)
        main.addWidget(bottom)
        main.setStretchFactor(0, 1)
        main.setSizes([520, 330])
        self.setCentralWidget(main)

        self.timer = QTimer(self, interval=15)
        self.timer.timeout.connect(self.tick)
        self.clock = QElapsedTimer()
        self.play_from = 0.0
        self.export_thread = None

        self._build_actions()
        self._build_effect_menu()
        self.canvas.file_dropped.connect(self.open_path)
        self.canvas.paint_toggled.connect(self.update_state)
        self.canvas.errors_changed.connect(
            lambda m: self.statusBar().showMessage(f"Effect error: {m}" if m else "", 0))
        self.doc.history_changed.connect(self.update_state)
        self.doc.structure.connect(self.update_state)
        self.update_state()
        self.resize(1280, 880)
        if errors:
            QTimer.singleShot(0, lambda: self.show_plugin_errors(errors))

    # -- menus -------------------------------------------------------------
    def action(self, menu, text, fn, shortcut=None, toolbar=False):
        a = QAction(text, self)
        if shortcut:
            a.setShortcut(QKeySequence(shortcut))
        a.triggered.connect(lambda _=False: fn())
        menu.addAction(a)
        if toolbar:
            self.toolbar.addAction(a)
        return a

    def _build_actions(self):
        self.toolbar = self.addToolBar("Main")
        self.toolbar.setMovable(False)
        self.toolbar.setToolButtonStyle(Qt.ToolButtonTextBesideIcon)
        f = self.menuBar().addMenu("&File")
        self.action(f, "Open image / project…", self.open_dialog, "Ctrl+O", True)
        self.a_save = self.action(f, "Save project", self.save, "Ctrl+S", True)
        self.a_save_as = self.action(f, "Save project as…", lambda: self.save(True), "Ctrl+Shift+S")
        self.a_export = self.action(f, "Export video…", self.export_dialog, "Ctrl+E", True)
        f.addSeparator()
        self.action(f, "Quit", self.close, "Ctrl+Q")
        self.toolbar.addSeparator()
        e = self.menuBar().addMenu("&Edit")
        self.a_undo = self.action(e, "Undo", lambda: self.doc.step_history(-1), "Ctrl+Z", True)
        self.a_redo = self.action(e, "Redo", lambda: self.doc.step_history(1), "Ctrl+Y", True)
        self.a_redo.setShortcuts([QKeySequence("Ctrl+Y"), QKeySequence("Ctrl+Shift+Z")])
        self.action(e, "Delete selected keyframe", self.curve.delete_selected, "Delete")
        self.a_paint = self.action(e, "Paint mask", self.toggle_paint, "B", True)
        self.a_paint.setCheckable(True)
        self.action(e, "Smaller brush", lambda: self.brush(1 / 1.2), "[")
        self.action(e, "Larger brush", lambda: self.brush(1.2), "]")
        v = self.menuBar().addMenu("&View")
        self.action(v, "Fit image", self.canvas.fit, "Ctrl+0")
        self.toolbar.addSeparator()
        p = self.menuBar().addMenu("&Playback")
        self.a_play = self.action(p, "Play", self.toggle_play, "Space", True)
        self.action(p, "Previous frame", lambda: self.step_frame(-1), ",")
        self.action(p, "Next frame", lambda: self.step_frame(1), ".")
        self.action(p, "Go to start", lambda: self.doc.set_time(0), "Home")
        self.toolbar.addSeparator()

    def _build_effect_menu(self):
        menu = self.menuBar().addMenu("E&ffects")
        categories, self.effect_actions = {}, []
        for effect in self.doc.effects.values():
            sub = categories.get(effect.category) or categories.setdefault(
                effect.category, menu.addMenu(effect.category))
            a = self.action(sub, effect.name, lambda e=effect: self.add_effect(e.id))
            a.setToolTip(effect.description or effect.name)
            if effect.icon:
                if Path(effect.icon).is_file():
                    a.setIcon(QIcon(effect.icon))
                else:
                    a.setIconText(f"{effect.icon} {effect.name}")
            if effect.toolbar:
                self.toolbar.addAction(a)
            self.effect_actions.append(a)
        menu.addSeparator()
        self.action(menu, "Open effects folder", lambda: QDesktopServices.openUrl(
            QUrl.fromLocalFile(str(self.effects_dir))))
        self.action(menu, "Reload effects", self.reload_effects, "F5")
        self.effect_menu = menu

    def reload_effects(self):
        effects, errors = discover(self.effects_dir)
        for a in list(self.toolbar.actions()):
            if a in self.effect_actions:
                self.toolbar.removeAction(a)
        self.menuBar().removeAction(self.effect_menu.menuAction())
        self.doc.effects = self.renderer.effects = effects
        self._build_effect_menu()
        self.doc.select(self.doc.layer_index)
        self.update_state()
        if errors:
            self.show_plugin_errors(errors)
        else:
            self.statusBar().showMessage(f"Loaded {len(effects)} effects", 3000)

    def show_plugin_errors(self, errors):
        QMessageBox.warning(self, "Some effects could not be loaded", "\n".join(errors))

    def update_state(self):
        has = self.doc.project.image is not None
        for a in (self.a_save, self.a_save_as, self.a_export, self.a_play, *self.effect_actions):
            a.setEnabled(has)
        self.a_paint.setEnabled(self.doc.effect is not None)
        self.a_paint.setChecked(self.canvas.painting)
        self.a_undo.setEnabled(self.doc.can_undo)
        self.a_redo.setEnabled(self.doc.can_redo)
        name = Path(self.doc.path).name if self.doc.path else "Untitled"
        self.setWindowTitle(f"{name}{' *' if self.doc.dirty else ''} - LiveImageMaker")

    # -- actions -----------------------------------------------------------
    def add_effect(self, effect_id):
        doc = self.doc
        effect = doc.effects[effect_id]
        count = sum(l.effect_id == effect_id for l in doc.project.layers)
        name = f"{effect.name} {count + 1}" if count else effect.name
        doc.project.layers.append(Layer(effect_id, name, doc.project.duration))
        doc.param_id = "strength"
        doc.select(len(doc.project.layers) - 1)
        doc.commit()

    def toggle_paint(self):
        if self.doc.effect:
            self.props.paint.setChecked(not self.canvas.painting)
        self.update_state()

    def brush(self, factor):
        self.canvas.radius = max(2.0, min(1000.0, self.canvas.radius * factor))
        self.canvas.brush_changed.emit()
        self.canvas.update()

    def toggle_play(self):
        if self.timer.isActive():
            self.stop()
        elif self.doc.project.image is not None:
            if self.doc.time >= self.doc.project.duration - 1 / self.doc.project.fps:
                self.doc.set_time(0)
            self.play_from = self.doc.time
            self.clock.start()
            self.timer.start()
            self.a_play.setText("Pause")

    def stop(self):
        self.timer.stop()
        self.a_play.setText("Play")

    def tick(self):
        duration = self.doc.project.duration
        self.doc.set_time((self.play_from + self.clock.elapsed() / 1000) % duration)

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
        path, _ = QFileDialog.getOpenFileName(
            self, "Open", "", f"Images and projects (*.limproj *.png *.jpg *.jpeg *.bmp *.webp *.tif *.tiff)")
        if path:
            self.open_path(path)

    def open_path(self, path):
        if not self.confirm_discard():
            return
        self.stop()
        try:
            if path.lower().endswith(".limproj"):
                project, saved_path = Project.load(path), path
            else:
                project, saved_path = Project(), None
                project.image = read_image(path)
        except Exception as e:
            QMessageBox.critical(self, "Could not open", f"{path}\n\n{e}")
            return
        doc = self.doc
        doc.project, doc.path, doc.time = project, saved_path, 0.0
        doc.reset_history()
        self.canvas.fit()
        doc.select(0 if project.layers else -1)
        doc.time_changed.emit()

    def save(self, ask=False):
        if self.doc.project.image is None:
            return False
        path = self.doc.path
        if ask or not path:
            path, _ = QFileDialog.getSaveFileName(self, "Save project", path or "project.limproj",
                                                  "LiveImageMaker project (*.limproj)")
            if not path:
                return False
            if not path.lower().endswith(".limproj"):
                path += ".limproj"
        try:
            self.doc.project.save(path)
        except Exception as e:
            QMessageBox.critical(self, "Could not save", str(e))
            return False
        self.doc.path = path
        self.doc.mark_saved()
        return True

    def export_dialog(self):
        if self.doc.project.image is None:
            return
        self.stop()
        dialog = QDialog(self)
        dialog.setWindowTitle("Export video")
        form = QFormLayout(dialog)
        fmt, quality, size = QComboBox(), QComboBox(), QComboBox()
        fmt.addItems(list(exporter.FORMATS))
        quality.addItems(list(exporter.QUALITY))
        for percent in (100, 75, 50, 25):
            w, h = exporter.output_size(self.doc.project, percent)
            size.addItem(f"{percent}%  ({w} x {h})", percent)
        fmt.currentTextChanged.connect(
            lambda t: quality.setEnabled(t.startswith(("MP4", "WebM"))))
        buttons = QDialogButtonBox(QDialogButtonBox.Ok | QDialogButtonBox.Cancel)
        buttons.accepted.connect(dialog.accept)
        buttons.rejected.connect(dialog.reject)
        form.addRow("Format", fmt)
        form.addRow("Quality", quality)
        form.addRow("Size", size)
        form.addRow(buttons)
        if dialog.exec() != QDialog.Accepted:
            return
        ext = exporter.FORMATS[fmt.currentText()][0]
        path, _ = QFileDialog.getSaveFileName(self, "Export to", "animation" + ext, f"*{ext}")
        if not path:
            return
        if not path.lower().endswith(ext):
            path += ext
        folder = Path(path).with_suffix("")
        if ext == ".png" and folder.is_dir() and any(folder.iterdir()):
            QMessageBox.warning(self, "Folder not empty", f"Choose another name:\n{folder}")
            return
        self.start_export(path, fmt.currentText(), quality.currentText(), size.currentData())

    def start_export(self, path, fmt, quality, percent):
        thread = ExportThread(self.doc.project, self.doc.effects, (path, fmt, quality, percent))
        bar = QProgressDialog("Rendering…", "Cancel", 0, exporter.frame_count(self.doc.project), self)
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
        if self.confirm_discard():
            self.stop()
            if self.export_thread:
                self.export_thread.stop = True
                self.export_thread.wait()
            e.accept()
        else:
            e.ignore()


def dark_palette():
    p = QPalette()
    colors = {"Window": "#26272c", "WindowText": "#e3e4e8", "Base": "#1d1e22",
              "AlternateBase": "#2b2d33", "Text": "#e3e4e8", "Button": "#33353c",
              "ButtonText": "#e3e4e8", "Highlight": "#3d6fd1", "HighlightedText": "#ffffff",
              "ToolTipBase": "#33353c", "ToolTipText": "#ffffff", "PlaceholderText": "#8a8c94",
              "Light": "#4a4c55", "Midlight": "#3d3f47", "Mid": "#2f3036", "Dark": "#18191c"}
    for role, color in colors.items():
        p.setColor(getattr(QPalette, role), QColor(color))
    for role in ("WindowText", "Text", "ButtonText"):
        p.setColor(QPalette.Disabled, getattr(QPalette, role), QColor("#6d6f77"))
    return p


def run(argv):
    app = QApplication(argv)
    app.setStyle("Fusion")
    app.setPalette(dark_palette())
    QImageReader.setAllocationLimit(1024)
    window = MainWindow()
    window.show()
    if len(argv) > 1:
        window.open_path(argv[1])
    return app.exec()
