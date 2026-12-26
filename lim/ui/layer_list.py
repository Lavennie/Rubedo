"""The list of effects: select several, drag to reorder, rename."""
from PySide6.QtCore import Qt, QSignalBlocker, QTimer, QItemSelectionModel
from PySide6.QtWidgets import (QWidget, QVBoxLayout, QHBoxLayout, QLabel, QPushButton,
                               QListWidget, QListWidgetItem, QAbstractItemView, QMenu)
from PySide6.QtGui import QPixmap, QIcon, QPainter

from .. import themes


class EffectList(QListWidget):
    def __init__(self, panel):
        super().__init__()
        self.panel = panel
        self.setSelectionMode(QAbstractItemView.ExtendedSelection)
        self.setDragDropMode(QAbstractItemView.InternalMove)
        self.setDefaultDropAction(Qt.MoveAction)
        self.setEditTriggers(QAbstractItemView.DoubleClicked)

    def paintEvent(self, e):
        painter = QPainter(self.viewport())
        themes.paint_background(painter, self.viewport().rect(), "effect_list")
        painter.end()
        super().paintEvent(e)

    def dropEvent(self, e):
        item = self.itemAt(e.position().toPoint())
        if item is None:
            target = self.count()
        else:
            rect = self.visualItemRect(item)
            target = self.row(item) + (e.position().y() > rect.center().y())
        e.setDropAction(Qt.IgnoreAction)     # we reorder the project ourselves
        e.accept()
        QTimer.singleShot(0, lambda: self.panel.move_selected_to(target))


class LayerPanel(QWidget):
    def __init__(self, doc):
        super().__init__()
        self.doc = doc
        self.menu_actions = {}
        self.add_menu_builder = None      # fills a submenu with all effects
        box = QVBoxLayout(self)
        box.addWidget(QLabel("Effects (applied top to bottom)\nDrag to reorder. Ctrl/Shift: select several."))
        self.list = EffectList(self)
        box.addWidget(self.list)
        row = QHBoxLayout()
        self.buttons = []
        for text, fn in (("Rename", self.rename), ("Copy", self.duplicate), ("Remove", self.remove)):
            b = QPushButton(text)
            b.clicked.connect(lambda _=False, fn=fn: fn())
            row.addWidget(b)
            self.buttons.append(b)
        box.addLayout(row)
        self.add_button = QPushButton("Add effect…")
        self.add_button.clicked.connect(self.show_add_menu)
        box.addWidget(self.add_button)
        self._pending = False
        self.list.itemSelectionChanged.connect(self.queue_selection)
        self.list.currentRowChanged.connect(self.queue_selection)
        self.list.itemChanged.connect(self.on_item)
        self.list.setContextMenuPolicy(Qt.CustomContextMenu)
        self.list.customContextMenuRequested.connect(self.context_menu)
        doc.structure.connect(self.rebuild)
        self.rebuild()

    def rebuild(self):
        doc, layers = self.doc, self.doc.project.layers
        with QSignalBlocker(self.list):
            if self.list.count() != len(layers):
                self.list.clear()
                for _ in layers:
                    item = QListWidgetItem()
                    item.setFlags(item.flags() | Qt.ItemIsUserCheckable | Qt.ItemIsEditable)
                    self.list.addItem(item)
            for i, layer in enumerate(layers):
                item = self.list.item(i)
                item.setText(layer.name)
                item.setCheckState(Qt.Checked if layer.enabled else Qt.Unchecked)
                icon = themes.icon_pixmap("effect_icon", 14)
                swatch = None if icon.isNull() else QIcon(icon)
                if len(doc.selected) > 1 and i in doc.selected:     # same colour as its curves
                    pixmap = QPixmap(12, 12)
                    pixmap.fill(themes.curve_color(doc.selected.index(i)))
                    swatch = QIcon(pixmap)
                    swatch.addPixmap(pixmap, QIcon.Selected)     # not tinted by the highlight
                item.setData(Qt.DecorationRole, swatch)
                missing = layer.effect_id not in doc.effects
                item.setToolTip(f"Effect folder '{layer.effect_id}' is missing" if missing else "")
            if doc.layer_index >= 0:
                self.list.setCurrentRow(doc.layer_index, QItemSelectionModel.NoUpdate)
            for i in range(len(layers)):
                self.list.item(i).setSelected(i in doc.selected)
        for b in self.buttons:
            b.setEnabled(doc.layer is not None)

    def queue_selection(self, *_):
        if not self._pending:     # wait until Qt has finished updating its selection
            self._pending = True
            QTimer.singleShot(0, self.apply_selection)

    def apply_selection(self):
        self._pending = False
        chosen = sorted(self.list.row(i) for i in self.list.selectedItems())
        if not chosen:
            if self.doc.selected:
                self.doc.select(-1)
            return
        current = self.list.currentRow()
        primary = current if current in chosen else chosen[0]
        if (primary, chosen) != (self.doc.layer_index, self.doc.selected):
            self.doc.select(primary, chosen)

    def on_item(self, item):
        row = self.list.row(item)
        layer = self.doc.project.layers[row]
        name = item.text().strip()
        enabled = item.checkState() == Qt.Checked
        if name and name != layer.name:
            layer.name = name
        if enabled != layer.enabled:
            for l in (self.doc.layers if row in self.doc.selected else [layer]):
                l.enabled = enabled
        self.doc.commit()
        self.rebuild()
        self.doc.changed.emit()

    def show_add_menu(self):
        if self.add_menu_builder and self.doc.project.source is not None:
            menu = QMenu(self)
            self.add_menu_builder(menu)
            menu.exec(self.add_button.mapToGlobal(self.add_button.rect().bottomLeft()))

    def context_menu(self, pos):
        menu = QMenu(self)
        if self.add_menu_builder and self.doc.project.source is not None:
            self.add_menu_builder(menu.addMenu("Add effect"))
        if self.doc.layer:
            menu.addSeparator()
            for i in ("rename_effect", "duplicate_effect", "delete",
                      "move_effect_up", "move_effect_down"):
                if i in self.menu_actions:
                    menu.addAction(self.menu_actions[i])
        if not menu.isEmpty():
            menu.exec(self.list.mapToGlobal(pos))

    def rename(self):
        if self.doc.layer:
            self.list.setFocus()
            self.list.editItem(self.list.item(self.doc.layer_index))

    def _reorder(self, new_order):
        doc = self.doc
        primary, chosen = doc.layer, doc.layers
        if new_order == doc.project.layers:
            return
        doc.project.layers[:] = new_order
        if primary:
            doc.select(new_order.index(primary), [new_order.index(l) for l in chosen])
        doc.commit()

    def move_selected_to(self, target):
        layers, chosen = self.doc.project.layers, self.doc.layers
        before = [l for l in layers[:target] if l not in chosen]
        after = [l for l in layers[target:] if l not in chosen]
        self._reorder(before + chosen + after)

    def move(self, d):
        order, chosen = list(self.doc.project.layers), self.doc.layers
        indices = sorted(self.doc.selected, reverse=d > 0)
        for i in indices:
            j = i + d
            if 0 <= j < len(order) and order[j] not in chosen:
                order[i], order[j] = order[j], order[i]
        self._reorder(order)

    def duplicate(self):
        doc = self.doc
        if not doc.layer:
            return
        copies = []
        for layer in reversed(doc.layers):
            copy = layer.copy()
            copy.name = f"{layer.name} copy"
            doc.project.layers.insert(doc.project.layers.index(layer) + 1, copy)
            copies.append(copy)
        rows = [doc.project.layers.index(c) for c in copies]
        doc.select(min(rows), rows)
        doc.commit()

    def remove(self):
        doc = self.doc
        if not doc.layer:
            return
        first, gone = doc.selected[0], doc.layers
        doc.project.layers[:] = [l for l in doc.project.layers if l not in gone]
        doc.keys = []
        doc.select(min(first, len(doc.project.layers) - 1))
        doc.commit()
