"""The list of effects: select several, drag to reorder, rename."""
from pathlib import Path

from PySide6.QtCore import Qt, QSignalBlocker, QTimer, QItemSelectionModel, QPoint, QPointF, QRectF, QSize
from PySide6.QtWidgets import (QWidget, QVBoxLayout, QHBoxLayout, QLabel, QPushButton,
                               QListWidget, QListWidgetItem, QAbstractItemView, QMenu,
                               QStyledItemDelegate, QStyle, QStyleOptionViewItem)
from PySide6.QtGui import QPixmap, QIcon, QPainter, QDrag, QColor, QPen

from .. import themes
from .widgets import effect_icon
from ..model import reaches, with_nested

INDENT = 18
DEPTH_ROLE, ON_ROLE = Qt.UserRole + 1, Qt.UserRole + 2


class NestDelegate(QStyledItemDelegate):
    """Shifts effects that are applied to one other effect, and says what each is applied to."""

    def paint(self, painter, option, index):
        depth, on = index.data(DEPTH_ROLE) or 0, index.data(ON_ROLE) or ""
        opt = QStyleOptionViewItem(option)
        if depth:
            opt.rect = option.rect.adjusted(depth * INDENT, 0, 0, 0)
        super().paint(painter, opt, index)
        painter.save()
        faint = themes.c("highlight_text" if option.state & QStyle.State_Selected else "text")
        faint.setAlpha(140)
        painter.setPen(faint)
        if depth:
            painter.drawText(option.rect.adjusted((depth - 1) * INDENT + 4, 0, 0, 0), Qt.AlignVCenter, "↳")
        if on:
            name = index.data(Qt.DisplayRole) or ""
            metrics = option.fontMetrics
            room = opt.rect.width() - metrics.horizontalAdvance(name) - 70
            if room > 30:
                painter.drawText(opt.rect.adjusted(0, 0, -6, 0), Qt.AlignRight | Qt.AlignVCenter,
                                 metrics.elidedText(on, Qt.ElideRight, room))
        painter.restore()

    def editorEvent(self, event, model, option, index):
        # the checkbox is drawn further right on a nested effect, so that is where it can be clicked
        opt = QStyleOptionViewItem(option)
        opt.rect = option.rect.adjusted((index.data(DEPTH_ROLE) or 0) * INDENT, 0, 0, 0)
        return super().editorEvent(event, model, opt, index)

    def updateEditorGeometry(self, editor, option, index):
        depth = index.data(DEPTH_ROLE) or 0
        super().updateEditorGeometry(editor, option, index)
        editor.setGeometry(editor.geometry().adjusted(depth * INDENT, 0, 0, 0))


class EffectList(QListWidget):
    def __init__(self, panel):
        super().__init__()
        self.panel = panel
        self.setSelectionMode(QAbstractItemView.ExtendedSelection)
        self.setIconSize(QSize(18, 18))
        self.setDragDropMode(QAbstractItemView.InternalMove)
        self.setDefaultDropAction(Qt.MoveAction)
        self.setEditTriggers(QAbstractItemView.DoubleClicked)
        self.setObjectName("effects")
        self.setDropIndicatorShown(False)       # Qt draws it under the highlight; we draw our own
        self.drop_row = None
        self.nest_row = None                    # dropping onto this effect applies to it
        self.setItemDelegate(NestDelegate(self))

    def paintEvent(self, e):
        painter = QPainter(self.viewport())
        themes.paint_background(painter, self.viewport().rect(), "effect_list")
        painter.end()
        super().paintEvent(e)
        if self.nest_row is not None and self.nest_row < self.count():
            painter = QPainter(self.viewport())
            painter.setRenderHint(QPainter.Antialiasing)
            painter.setPen(themes.c("accent").lighter(140))
            box = QRectF(self.visualItemRect(self.item(self.nest_row))).adjusted(2, 1, -2, -1)
            painter.drawRoundedRect(box, 5, 5)
            painter.drawText(box.adjusted(0, 0, -8, 0), Qt.AlignRight | Qt.AlignVCenter, "apply to this")
            painter.end()
        if self.drop_row is not None and self.count():
            if self.drop_row < self.count():
                y = self.visualItemRect(self.item(self.drop_row)).top()
            else:
                y = self.visualItemRect(self.item(self.count() - 1)).bottom() + 1
            y = max(2, min(self.viewport().height() - 3, y))
            painter = QPainter(self.viewport())
            painter.setRenderHint(QPainter.Antialiasing)
            color, width = themes.c("accent").lighter(140), self.viewport().width()
            painter.fillRect(QRectF(6, y - 1.5, width - 12, 3), color)
            painter.setPen(Qt.NoPen)
            painter.setBrush(color)
            for x in (6, width - 6):
                painter.drawEllipse(QPointF(x, y), 4, 4)
            painter.end()

    def row_for(self, pos):
        """Where a drop at pos would put the dragged effects."""
        item = self.itemAt(pos.toPoint())
        if item is None:
            return self.count()
        return self.row(item) + (pos.y() > self.visualItemRect(item).center().y())

    def onto(self, pos):
        """The effect the mouse is in the middle of (not one of the dragged ones)."""
        item = self.itemAt(pos.toPoint())
        if item is None or item.isSelected():
            return None
        r = self.visualItemRect(item)
        return self.row(item) if abs(pos.y() - r.center().y()) < r.height() * 0.27 else None

    def startDrag(self, actions):
        items = self.selectedItems()
        if not items:
            return
        # a small see-through tag beside the mouse, so the drop line stays in view
        text = items[0].text() if len(items) == 1 else f"{len(items)} effects"
        metrics = self.fontMetrics()
        tag = QPixmap(metrics.horizontalAdvance(text) + 16, metrics.height() + 8)
        tag.fill(Qt.transparent)
        painter = QPainter(tag)
        color = themes.c("accent")
        color.setAlpha(150)
        painter.setBrush(color)
        painter.setPen(Qt.NoPen)
        painter.drawRoundedRect(tag.rect(), 5, 5)
        painter.setPen(themes.c("highlight_text"))
        painter.drawText(tag.rect(), Qt.AlignCenter, text)
        painter.end()
        drag = QDrag(self)
        drag.setMimeData(self.model().mimeData(self.selectedIndexes()))
        drag.setPixmap(tag)
        drag.setHotSpot(QPoint(-14, -6))
        drag.exec(Qt.MoveAction)
        self.drop_row = self.nest_row = None
        self.viewport().update()

    def dragMoveEvent(self, e):
        super().dragMoveEvent(e)
        self.nest_row = self.onto(e.position())
        self.drop_row = None if self.nest_row is not None else self.row_for(e.position())
        e.accept()
        self.viewport().update()

    def dragLeaveEvent(self, e):
        super().dragLeaveEvent(e)
        self.drop_row = self.nest_row = None
        self.viewport().update()

    def dropEvent(self, e):
        target, onto = self.row_for(e.position()), self.onto(e.position())
        self.drop_row = self.nest_row = None
        self.viewport().update()
        e.setDropAction(Qt.IgnoreAction)     # we reorder the project ourselves
        e.accept()
        if onto is None:
            QTimer.singleShot(0, lambda: self.panel.move_selected_to(target))
        else:
            QTimer.singleShot(0, lambda: self.panel.nest_selected(onto))


class LayerPanel(QWidget):
    def __init__(self, doc):
        super().__init__()
        self.doc = doc
        self.menu_actions = {}
        self.add_menu_builder = None      # fills a submenu with all effects
        box = QVBoxLayout(self)
        box.addWidget(QLabel("Effects (applied top to bottom)\nDrag to reorder, drop onto one to apply to it."))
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
                curve = doc.selected.index(i) if len(doc.selected) > 1 and i in doc.selected else None
                item.setData(Qt.DecorationRole, self.icon(doc.effects.get(layer.effect_id), curve))
                depth, on = self.describe(layer)
                track = layer.tracks.get("shape_only")
                if track and (track.value or track.keys):
                    on = f"shape only, {on}" if on else "shape only"
                item.setData(DEPTH_ROLE, depth)
                item.setData(ON_ROLE, on)
                missing = layer.effect_id not in doc.effects
                item.setToolTip(f"Effect folder '{layer.effect_id}' is missing" if missing else "")
            if doc.layer_index >= 0:
                self.list.setCurrentRow(doc.layer_index, QItemSelectionModel.NoUpdate)
            for i in range(len(layers)):
                self.list.item(i).setSelected(i in doc.selected)
        for b in self.buttons:
            b.setEnabled(doc.layer is not None)

    def icon(self, effect, curve):
        """The effect's picture; with several selected, a dot in the colour of its curves."""
        spare = themes.icon_pixmap("effect_icon", 40)         # the theme's, for effects without one
        if effect and effect.icon and (Path(effect.icon).is_file() or spare.isNull()):
            pixmap = effect_icon(effect.icon).pixmap(40, 40)
        else:
            pixmap = QPixmap(40, 40)
            pixmap.fill(Qt.transparent)
            painter = QPainter(pixmap)
            painter.drawPixmap(0, 0, spare)
            painter.end()
        if curve is not None:
            painter = QPainter(pixmap)
            painter.setRenderHint(QPainter.Antialiasing)
            painter.setPen(QPen(QColor(0, 0, 0, 170), 2))
            painter.setBrush(themes.curve_color(curve))
            side = pixmap.width() * 0.46
            painter.drawEllipse(QRectF(pixmap.width() - side - 1, pixmap.height() - side - 1, side, side))
            painter.end()
        icon = QIcon(pixmap)
        icon.addPixmap(pixmap, QIcon.Selected)                # not tinted by the highlight
        return icon

    def describe(self, layer):
        """(how far it is indented, what to write beside it)."""
        by_uid = {l.uid: l for l in self.doc.project.layers}
        depth, step, seen = 0, layer, set()
        while len(step.targets) == 1 and step.targets[0] in by_uid and step.uid not in seen:
            seen.add(step.uid)
            step = by_uid[step.targets[0]]
            depth += 1
        if not layer.targets:
            return depth, ""
        names = [by_uid[u].name for u in layer.targets if u in by_uid]
        return depth, "on " + ", ".join(names) if names else "on nothing"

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
            if any(l.targets for l in self.doc.layers):
                menu.addAction("Apply to the whole picture", self.unnest)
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

    def _reorder(self, new_order, changed=False):
        doc = self.doc
        primary, chosen = doc.layer, doc.layers
        if new_order == doc.project.layers and not changed:
            return
        doc.project.layers[:] = new_order
        if primary:
            doc.select(new_order.index(primary), [new_order.index(l) for l in chosen])
        doc.commit()
        doc.structure.emit()
        doc.changed.emit()

    def nest_selected(self, row):
        """Applies the selected effects to the one in this row and lists them under it."""
        layers = self.doc.project.layers
        parent = layers[row]
        chosen = [l for l in self.doc.layers if l is not parent and not reaches(layers, parent, l)]
        if not chosen:
            return
        for layer in chosen:
            layer.targets = [parent.uid]
        moved = with_nested(layers, chosen)
        rest = [l for l in layers if l not in moved]
        at = max(rest.index(l) for l in with_nested(rest, [parent])) + 1
        self._reorder(rest[:at] + moved + rest[at:], changed=True)

    def unnest(self):
        for layer in self.doc.layers:
            layer.targets = []
        self.doc.commit()
        self.doc.structure.emit()
        self.doc.changed.emit()

    def move_selected_to(self, target):
        layers, chosen = self.doc.project.layers, self.doc.layers
        after = next((l for l in layers[target:] if l not in chosen), None)
        # dropped among the effects under a parent: join them; dropped outside: leave the parent
        joins = list(after.targets) if after is not None and len(after.targets) == 1 else None
        changed = False
        for layer in chosen:
            if len(layer.targets) > 1 or (len(layer.targets) == 1 and any(
                    l.uid == layer.targets[0] for l in chosen)):
                continue
            new = [] if joins is None or any(reaches(layers, l, layer) or l.uid == joins[0] for l in [layer]) else joins
            if joins is not None:
                parent = next((l for l in layers if l.uid == joins[0]), None)
                new = [] if parent is None or parent is layer or reaches(layers, parent, layer) else joins
            changed = changed or new != layer.targets
            layer.targets = list(new)
        before = [l for l in layers[:target] if l not in chosen]
        after = [l for l in layers[target:] if l not in chosen]
        self._reorder(before + chosen + after, changed)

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
        group = with_nested(doc.project.layers, doc.layers)
        made = {l.uid: l.copy() for l in group}
        for layer in group:
            copy = made[layer.uid]
            copy.name = f"{layer.name} copy"
            copy.targets = [made[u].uid if u in made else u for u in layer.targets]
        at = doc.project.layers.index(group[-1]) + 1
        copies = list(made.values())
        doc.project.layers[at:at] = copies
        rows = [doc.project.layers.index(c) for c in copies]
        doc.select(min(rows), rows)
        doc.commit()

    def remove(self):
        doc = self.doc
        if not doc.layer:
            return
        first, gone = doc.selected[0], with_nested(doc.project.layers, doc.layers)
        doc.project.layers[:] = [l for l in doc.project.layers if l not in gone]
        doc.keys = []
        doc.select(min(first, len(doc.project.layers) - 1))
        doc.commit()
