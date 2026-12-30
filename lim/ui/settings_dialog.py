"""Settings: text size, colour themes, shortcut schemes and favourite effects."""
import copy

from PySide6.QtCore import Qt
from PySide6.QtGui import QColor, QKeySequence, QPixmap, QIcon
from PySide6.QtWidgets import (QDialog, QVBoxLayout, QHBoxLayout, QFormLayout, QGridLayout, QWidget,
                               QTabWidget, QDialogButtonBox, QComboBox, QPushButton, QSpinBox,
                               QLabel, QFileDialog, QListWidget, QListWidgetItem, QInputDialog, QMessageBox,
                               QScrollArea, QTableWidget, QTableWidgetItem, QKeySequenceEdit,
                               QHeaderView, QTreeWidget, QTreeWidgetItem, QLineEdit, QApplication)

from .. import themes, hotkeys
from .color_picker import pick_color, pick_hex, named_colors, store_named


def swatch(color):
    pm = QPixmap(32, 16)
    pm.fill(QColor(color))
    return QIcon(pm)


def button(text, fn):
    b = QPushButton(text)
    b.clicked.connect(lambda _=False: fn())
    return b


def row(*widgets):
    box = QHBoxLayout()
    for w in widgets:
        box.addWidget(w)
    return box


class SettingsDialog(QDialog):
    """Works on copies; nothing is stored until OK or Apply."""

    def __init__(self, window):
        super().__init__(window)
        self.window_ = window
        s = window.settings
        self.data = copy.deepcopy(s.data)
        self.theme = themes.load(self.data["theme"])
        self.setWindowTitle("Settings")
        self.resize(720, 620)
        box = QVBoxLayout(self)
        tabs = QTabWidget()
        tabs.addTab(self._general(), "General")
        tabs.addTab(self._themes(), "Themes")
        tabs.addTab(self._colors(), "Saved colours")
        tabs.addTab(self._shortcuts(), "Shortcuts")
        tabs.addTab(self._favorites(), "Favorite effects")
        box.addWidget(tabs)
        self.tabs = tabs
        buttons = QDialogButtonBox(QDialogButtonBox.Ok | QDialogButtonBox.Apply
                                   | QDialogButtonBox.Cancel)
        buttons.accepted.connect(lambda: self.apply() and self.accept())
        buttons.button(QDialogButtonBox.Apply).clicked.connect(lambda _=False: self.apply())
        buttons.rejected.connect(self.reject)
        box.addWidget(buttons)

    def apply(self):
        extra = self.folders["extra_themes"].text().strip()
        try:
            themes.set_folder(self.window_.settings.folder, extra)     # where the theme is saved to
            if self.theme["name"] not in themes.BUILTIN:
                themes.save(self.theme)
        except (ValueError, OSError) as e:
            QMessageBox.warning(self, "Theme", str(e))
            return False
        self.data["theme"] = self.theme["name"]
        self.data["colors"] = self.window_.settings["colors"]     # saved as they are edited
        self.data["text_size"] = self.size.value()
        self.data["handle_opacity"] = self.handle_opacity.value()
        for key, edit in self.folders.items():
            self.data[key] = edit.text().strip()
        self.data["favorites"] = self.read_favorites()
        self.window_.settings.data = copy.deepcopy(self.data)
        self.window_.apply_settings()
        return True

    def reject(self):
        themes.set_folder(self.window_.settings.folder, self.window_.settings["extra_themes"])
        super().reject()

    def browse(self, edit):
        folder = QFileDialog.getExistingDirectory(self, "Choose a folder", edit.text())
        if folder:
            edit.setText(folder)

    def _general(self):
        page = QWidget()
        form = QFormLayout(page)
        self.size = QSpinBox()
        self.size.setRange(7, 24)
        self.size.setValue(self.data["text_size"])
        self.size.setSuffix(" pt")
        form.addRow("Text size", self.size)
        self.handle_opacity = QSpinBox()
        self.handle_opacity.setRange(10, 100)
        self.handle_opacity.setSuffix(" %")
        self.handle_opacity.setValue(self.data["handle_opacity"])
        self.handle_opacity.setToolTip("How solid handles, mask tint and mask paths are over the picture")
        form.addRow("Handle opacity", self.handle_opacity)
        self.folders = {}
        for key, label in (("extra_effects", "Extra effects folder"),
                           ("extra_themes", "Extra themes folder")):
            edit = QLineEdit(self.data[key])
            edit.setPlaceholderText("not set")
            self.folders[key] = edit
            line = row(edit, button("Browse…", lambda edit=edit: self.browse(edit)),
                       button("Clear", edit.clear))
            form.addRow(label, line)
        note = QLabel("Extra folders are loaded as well as the ones in the app. Keep them outside the "
                      "app folder and they stay if the app is deleted. An effect or theme there "
                      "replaces one of the same name. With an extra themes folder, themes you save go "
                      "into it.")
        note.setWordWrap(True)
        form.addRow(note)
        where = QLabel(f"Settings and themes are stored in:\n{self.window_.settings.folder}")
        where.setWordWrap(True)
        form.addRow(where)
        return page

    # -- named colours ---------------------------------------------------------
    def _colors(self):
        page = QWidget()
        box = QVBoxLayout(page)
        note = QLabel("Named colours appear in every colour field and in the colour picker. "
                      "Changes here are kept right away.")
        note.setWordWrap(True)
        box.addWidget(note)
        self.color_list = QListWidget()
        self.color_list.itemDoubleClicked.connect(lambda _: self.edit_named())
        box.addWidget(self.color_list, 1)
        box.addLayout(row(button("Add…", self.add_named), button("Change colour…", self.edit_named),
                          button("Rename…", self.rename_named), button("Delete", self.delete_named)))
        self.show_named()
        return page

    def show_named(self):
        current = self.color_list.currentRow()
        self.color_list.clear()
        for name, value in named_colors():
            self.color_list.addItem(QListWidgetItem(swatch(f"#{value:06x}"), f"{name}   #{value:06x}"))
        self.color_list.setCurrentRow(min(current, self.color_list.count() - 1))

    def add_named(self):
        value = pick_color(self, 0xB48CF2)
        if value is None:
            return
        name, ok = QInputDialog.getText(self, "Save colour", "Name:")
        if ok and name.strip():
            store_named([c for c in named_colors() if c[0] != name.strip()] + [(name.strip(), value)])
        self.show_named()

    def edit_named(self):
        colors, i = named_colors(), self.color_list.currentRow()
        if 0 <= i < len(colors):
            value = pick_color(self, colors[i][1])
            if value is not None:
                colors = named_colors()
                colors[i] = (colors[i][0], value)
                store_named(colors)
            self.show_named()

    def rename_named(self):
        colors, i = named_colors(), self.color_list.currentRow()
        if 0 <= i < len(colors):
            name, ok = QInputDialog.getText(self, "Rename", "Name:", text=colors[i][0])
            if ok and name.strip():
                colors[i] = (name.strip(), colors[i][1])
                store_named(colors)
            self.show_named()

    def delete_named(self):
        colors, i = named_colors(), self.color_list.currentRow()
        if 0 <= i < len(colors):
            del colors[i]
            store_named(colors)
            self.show_named()

    # -- themes ------------------------------------------------------------------
    def _themes(self):
        page = QWidget()
        box = QVBoxLayout(page)
        self.theme_box = QComboBox()
        self.theme_box.addItems(themes.names())
        self.theme_box.setCurrentText(self.theme["name"])
        self.theme_box.currentTextChanged.connect(self.choose_theme)
        self.delete_theme_button = button("Delete", self.delete_theme)
        box.addLayout(row(QLabel("Theme"), self.theme_box, button("New copy…", self.copy_theme),
                          self.delete_theme_button))
        self.note = QLabel()
        self.note.setWordWrap(True)
        box.addWidget(self.note)
        body = QWidget()
        grid = QGridLayout(body)
        self.color_buttons = {}
        for i, (key, title) in enumerate(themes.COLOR_NAMES.items()):
            b = button("", lambda key=key: self.pick_color(key))
            self.color_buttons[key] = b
            grid.addWidget(QLabel(title), i // 2, (i % 2) * 2)
            grid.addWidget(b, i // 2, (i % 2) * 2 + 1)
        n = len(themes.COLOR_NAMES) // 2 + 1

        grid.addWidget(QLabel("<b>Curve colors</b>"), n, 0, 1, 4)
        self.palette_kind = QComboBox()
        self.palette_kind.addItems(themes.PALETTE_KINDS)
        grid.addLayout(row(self.palette_kind, button("Generate from base color…", self.generate)),
                       n + 1, 0, 1, 4)
        self.curve_buttons = [button("", lambda i=i: self.pick_curve(i)) for i in range(8)]
        grid.addLayout(row(*self.curve_buttons), n + 2, 0, 1, 4)
        self.style_box = QComboBox()
        self.style_box.addItems(list(themes.LINE_STYLES))
        self.style_box.activated.connect(self.set_styles)
        grid.addWidget(QLabel("Curve lines (several effects)"), n + 3, 0, 1, 2)
        grid.addWidget(self.style_box, n + 3, 2, 1, 2)

        grid.addWidget(QLabel("<b>Images</b>"), n + 4, 0, 1, 4)
        self.image_labels = {}
        for i, (role, title) in enumerate(themes.IMAGE_ROLES.items()):
            label = QLineEdit()
            label.setReadOnly(True)
            self.image_labels[role] = label
            grid.addWidget(QLabel(title), n + 5 + i, 0)
            grid.addWidget(label, n + 5 + i, 1)
            grid.addWidget(button("Choose…", lambda r=role: self.pick_image(r)), n + 5 + i, 2)
            grid.addWidget(button("None", lambda r=role: self.set_image(r, "")), n + 5 + i, 3)
        scroll = QScrollArea()
        scroll.setWidgetResizable(True)
        scroll.setWidget(body)
        box.addWidget(scroll)
        self.theme_body = body
        self.show_theme()
        return page

    def show_theme(self):
        custom = self.theme["name"] not in themes.BUILTIN
        self.note.setText("" if custom else
                          "Built-in themes are read only. Press “New copy…” to make your own.")
        self.theme_body.setEnabled(custom)
        self.delete_theme_button.setEnabled(custom)
        for key, b in self.color_buttons.items():
            color = self.theme["colors"][key]
            b.setIcon(swatch(color))
            b.setText(color)
        for i, b in enumerate(self.curve_buttons):
            b.setIcon(swatch(self.theme["curves"][i % len(self.theme["curves"])]))
        for role, label in self.image_labels.items():
            label.setText(self.theme["images"].get(role, ""))
        for name, styles in themes.LINE_STYLES.items():
            if styles == self.theme["styles"]:
                self.style_box.setCurrentText(name)

    def choose_theme(self, name):
        if not name:
            return
        try:
            if self.theme["name"] not in themes.BUILTIN:
                themes.save(self.theme)          # keep edits made to the previous one
        except (ValueError, OSError) as e:
            QMessageBox.warning(self, "Theme", str(e))
        self.theme = themes.load(name)
        self.show_theme()

    def copy_theme(self, name=None):
        if name is None:
            name, ok = QInputDialog.getText(self, "New theme", "Name")
            if not ok:
                return
        theme = copy.deepcopy(self.theme)
        theme["name"] = name.strip()
        try:
            name = themes.save(theme)
        except (ValueError, OSError) as e:
            return QMessageBox.warning(self, "Theme", str(e))
        self.theme_box.blockSignals(True)
        self.theme_box.clear()
        self.theme_box.addItems(themes.names())
        self.theme_box.setCurrentText(name)
        self.theme_box.blockSignals(False)
        self.theme = themes.load(name)
        self.show_theme()

    def delete_theme(self):
        themes.delete(self.theme["name"])
        self.theme = themes.load("Dark")
        self.theme_box.blockSignals(True)
        self.theme_box.clear()
        self.theme_box.addItems(themes.names())
        self.theme_box.blockSignals(False)
        self.show_theme()

    def pick_color(self, key):
        color = pick_hex(self, self.theme["colors"][key])
        if color is not None:
            self.theme["colors"][key] = color
            self.show_theme()

    def pick_curve(self, i):
        curves = self.theme["curves"]
        value = pick_color(self, QColor(curves[i % len(curves)]).rgb() & 0xFFFFFF)
        if value is not None:
            curves[i % len(curves)] = f"#{value:06x}"
            self.show_theme()

    def generate(self):
        value = pick_color(self, QColor(self.theme["curves"][0]).rgb() & 0xFFFFFF)
        if value is not None:
            self.theme["curves"] = themes.generate_palette(self.palette_kind.currentText(),
                                                           f"#{value:06x}")
            self.show_theme()

    def set_styles(self):
        self.theme["styles"] = themes.LINE_STYLES[self.style_box.currentText()]

    def pick_image(self, role):
        path, _ = QFileDialog.getOpenFileName(self, "Image", "", "Images (*.png *.jpg *.jpeg *.webp *.bmp)")
        if path:
            self.set_image(role, path)

    def set_image(self, role, path):
        if path:
            self.theme["images"][role] = path
        else:
            self.theme["images"].pop(role, None)
        self.show_theme()

    # -- shortcuts -----------------------------------------------------------------
    def _shortcuts(self):
        page = QWidget()
        box = QVBoxLayout(page)
        self.scheme_box = QComboBox()
        self.scheme_box.addItems(["Default", *self.data["hotkey_schemes"]])
        self.scheme_box.setCurrentText(self.data["hotkey_scheme"])
        if self.scheme_box.currentText() != self.data["hotkey_scheme"]:
            self.data["hotkey_scheme"] = "Default"
        self.scheme_box.currentTextChanged.connect(self.choose_scheme)
        self.delete_scheme_button = button("Delete", self.delete_scheme)
        box.addLayout(row(QLabel("Active scheme"), self.scheme_box,
                          button("New copy…", self.copy_scheme), self.delete_scheme_button))
        hint = QLabel("Click a key field and press the new shortcut. The chosen scheme is the "
                      "active one. Copy “Default” to make changes.")
        hint.setWordWrap(True)
        box.addWidget(hint)
        self.names = self.window_.action_names()
        self.table = QTableWidget(len(self.names), 2)
        self.table.setHorizontalHeaderLabels(["Command", "Shortcut"])
        self.table.verticalHeader().hide()
        self.table.horizontalHeader().setSectionResizeMode(0, QHeaderView.Stretch)
        self.table.setColumnWidth(1, 220)
        self.editors = {}
        for i, (action, title) in enumerate(self.names.items()):
            item = QTableWidgetItem(title)
            item.setFlags(Qt.ItemIsEnabled)
            self.table.setItem(i, 0, item)
            editor = QKeySequenceEdit()
            editor.setClearButtonEnabled(True)
            editor.editingFinished.connect(lambda a=action: self.set_key(a))
            editor.keySequenceChanged.connect(lambda seq, a=action: seq.isEmpty() and self.set_key(a))
            self.editors[action] = editor
            self.table.setCellWidget(i, 1, editor)
        box.addWidget(self.table)
        self.conflicts = QLabel()
        self.conflicts.setWordWrap(True)
        box.addWidget(self.conflicts)
        self.show_scheme()
        return page

    def overrides(self):
        return self.data["hotkey_schemes"].get(self.data["hotkey_scheme"], {})

    def show_scheme(self):
        keys, warnings = hotkeys.resolve(self.overrides())
        custom = self.data["hotkey_scheme"] != "Default"
        for action, editor in self.editors.items():
            editor.blockSignals(True)
            editor.setKeySequence(QKeySequence((keys.get(action) or [""])[0]))
            editor.blockSignals(False)
            editor.setEnabled(custom)
        self.delete_scheme_button.setEnabled(custom)
        self.conflicts.setText("\n".join(warnings))

    def set_key(self, action):
        if self.data["hotkey_scheme"] == "Default":
            return
        text = self.editors[action].keySequence().toString()
        current = (hotkeys.resolve(self.overrides())[0].get(action) or [""])[0]
        if text != QKeySequence(current).toString():
            self.overrides()[action] = text
            self.show_scheme()

    def choose_scheme(self, name):
        self.data["hotkey_scheme"] = name
        self.show_scheme()

    def copy_scheme(self, name=None):
        if name is None:
            name, ok = QInputDialog.getText(self, "New shortcut scheme", "Name")
            if not ok:
                return
        name = name.strip()
        if not name or name == "Default" or name in self.data["hotkey_schemes"]:
            return QMessageBox.warning(self, "Shortcuts", "Choose a different name.")
        self.data["hotkey_schemes"][name] = dict(self.overrides())
        self.scheme_box.addItem(name)
        self.scheme_box.setCurrentText(name)

    def delete_scheme(self):
        name = self.data["hotkey_scheme"]
        if name != "Default":
            self.data["hotkey_schemes"].pop(name, None)
            self.scheme_box.removeItem(self.scheme_box.findText(name))

    # -- favourites ---------------------------------------------------------------
    def _favorites(self):
        page = QWidget()
        box = QVBoxLayout(page)
        hint = QLabel("Effects shown in the toolbar. A group with a name becomes a drop-down button; "
                      "the unnamed group shows its effects directly. Drag to reorder.")
        hint.setWordWrap(True)
        box.addWidget(hint)
        self.tree = QTreeWidget()
        self.tree.setHeaderHidden(True)
        self.tree.setDragDropMode(QTreeWidget.InternalMove)
        for group in self.data["favorites"]:
            node = self.add_group(group.get("group", ""))
            for effect in group.get("effects", []):
                self.add_favorite(effect, node)
        self.tree.expandAll()
        box.addWidget(self.tree)
        self.effect_box = QComboBox()
        for e in self.window_.doc.effects.values():
            self.effect_box.addItem(f"{e.category.replace('/', ' › ')}: {e.name}", e.id)
        box.addLayout(row(self.effect_box, button("Add to selected group", self.add_chosen)))
        box.addLayout(row(button("New group…", self.new_group), button("Remove", self.remove_item)))
        return page

    def add_group(self, name):
        node = QTreeWidgetItem(self.tree, [name or "(direct buttons)"])
        node.setData(0, Qt.UserRole, name)
        node.setFlags(Qt.ItemIsEnabled | Qt.ItemIsSelectable | Qt.ItemIsDropEnabled)
        return node

    def add_favorite(self, effect_id, node):
        effect = self.window_.doc.effects.get(effect_id)
        item = QTreeWidgetItem(node, [effect.name if effect else f"{effect_id} (missing)"])
        item.setData(0, Qt.UserRole, effect_id)
        item.setFlags(Qt.ItemIsEnabled | Qt.ItemIsSelectable | Qt.ItemIsDragEnabled)

    def current_group(self):
        item = self.tree.currentItem()
        if item is None:
            return self.tree.topLevelItem(0) or self.add_group("")
        return item.parent() or item

    def add_chosen(self):
        node = self.current_group()
        effect = self.effect_box.currentData()
        if effect not in [node.child(i).data(0, Qt.UserRole) for i in range(node.childCount())]:
            self.add_favorite(effect, node)
            node.setExpanded(True)

    def new_group(self, name=None):
        if name is None:
            name, ok = QInputDialog.getText(self, "New group", "Name")
            if not ok:
                return
        self.tree.setCurrentItem(self.add_group(name.strip()))

    def remove_item(self):
        item = self.tree.currentItem()
        if item:
            (item.parent() or self.tree.invisibleRootItem()).removeChild(item)

    def read_favorites(self):
        out = []
        for i in range(self.tree.topLevelItemCount()):
            node = self.tree.topLevelItem(i)
            out.append({"group": node.data(0, Qt.UserRole),
                        "effects": [node.child(j).data(0, Qt.UserRole)
                                    for j in range(node.childCount())]})
        return out


class CurveDialog(QDialog):
    """Parameters for generating a wave into the selected properties."""

    def __init__(self, parent, start, end, shapes):
        super().__init__(parent)
        self.setWindowTitle("Generate curve")
        form = QFormLayout(self)
        self.shape = QComboBox()
        self.shape.addItems(shapes)
        form.addRow("Shape", self.shape)
        self.spins = {}
        from .widgets import spin
        for key, title, lo, hi, value, decimals, suffix in (
                ("start", "From", 0, 36000, start, 2, " s"), ("end", "To", 0, 36000, end, 2, " s"),
                ("cycles", "Cycles / points", 1, 200, 4, 0, ""),
                ("low", "Lowest (share of range)", 0, 100, 0, 0, " %"),
                ("high", "Highest (share of range)", 0, 100, 50, 0, " %"),
                ("seed", "Random seed", 0, 9999, 1, 0, "")):
            self.spins[key] = spin(lo, hi, value, 1, decimals, suffix)
            form.addRow(title, self.spins[key])
        buttons = QDialogButtonBox(QDialogButtonBox.Ok | QDialogButtonBox.Cancel)
        buttons.accepted.connect(self.accept)
        buttons.rejected.connect(self.reject)
        form.addRow(buttons)

    def values(self):
        v = {k: s.value() for k, s in self.spins.items()}
        return (self.shape.currentText(), v["start"], v["end"], int(v["cycles"]),
                v["low"] / 100, v["high"] / 100, int(v["seed"]))
