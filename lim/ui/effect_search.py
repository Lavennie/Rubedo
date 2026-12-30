"""A search box over all effects: type a few words, press Enter to add one."""
from PySide6.QtCore import Qt, QEvent
from PySide6.QtWidgets import QDialog, QVBoxLayout, QLineEdit, QListWidget, QListWidgetItem, QLabel, QApplication


def searchable(effect):
    """Everything an effect can be found by: names of the effect, its category and its styles."""
    words = [effect.name, effect.category, effect.description or ""]
    for p in effect.params:
        if p.id in ("react", "playback", "shape_only"):
            continue
        words += list(getattr(p, "options", None) or [])
    return " ".join(words).lower()


def matches(effects, text):
    """Effects containing every typed word, those whose name fits coming first."""
    words = text.lower().split()
    found = [e for e in effects if all(w in searchable(e) for w in words)]
    typed = " ".join(words)
    found.sort(key=lambda e: (e.name.lower() != typed, not e.name.lower().startswith(typed),
                              not all(w in e.name.lower() for w in words), e.category, e.name))
    return found


class EffectSearch(QDialog):
    def __init__(self, parent, effects, icon_of):
        super().__init__(parent)
        self.setWindowTitle("Find effect")
        self.resize(460, 520)
        self.effects, self.icon_of, self.chosen = list(effects), icon_of, None
        layout = QVBoxLayout(self)
        self.box = QLineEdit()
        self.box.setPlaceholderText("Type what you are looking for: rain, fire, lava, blush, glass…")
        self.box.setClearButtonEnabled(True)
        self.list = QListWidget()
        self.info = QLabel()
        self.info.setWordWrap(True)
        self.info.setMinimumHeight(48)
        for w in (self.box, self.list, self.info):
            layout.addWidget(w)
        self.box.textChanged.connect(self.refill)
        self.list.currentItemChanged.connect(self.describe)
        self.list.itemActivated.connect(lambda item: self.choose())
        self.box.returnPressed.connect(self.choose)
        self.box.installEventFilter(self)
        self.refill("")
        self.box.setFocus()

    def refill(self, text):
        self.list.clear()
        for e in matches(self.effects, text):
            item = QListWidgetItem(self.icon_of(e.icon), f"{e.name}   ·   {e.category.replace('/', ' › ')}")
            item.setData(Qt.UserRole, e.id)
            item.setToolTip(e.description or e.name)
            self.list.addItem(item)
        if self.list.count():
            self.list.setCurrentRow(0)
        else:
            self.info.setText("Nothing found. Try fewer or other words.")

    def describe(self, item, _previous=None):
        if item is None:
            return
        effect = next(e for e in self.effects if e.id == item.data(Qt.UserRole))
        styles = next(([p.options[i] for i in p.display_order()] for p in effect.params if p.type == "choice" and p.id not in ("react", "playback", "shape_only")), None)
        text = effect.description or effect.name
        if styles:
            text += "\nIncludes: " + ", ".join(styles)
        self.info.setText(text)

    def eventFilter(self, obj, event):
        # the arrow keys move through the results while the cursor stays in the search box
        if obj is self.box and event.type() == QEvent.KeyPress and \
                event.key() in (Qt.Key_Up, Qt.Key_Down, Qt.Key_PageUp, Qt.Key_PageDown):
            QApplication.sendEvent(self.list, event)
            return True
        return super().eventFilter(obj, event)

    def choose(self):
        item = self.list.currentItem()
        if item is not None:
            self.chosen = item.data(Qt.UserRole)
            self.accept()
