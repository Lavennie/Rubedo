"""Help > About Rubedo: the picture of the loading screen, the version and who made it."""
from pathlib import Path

from PySide6.QtCore import Qt
from PySide6.QtGui import QPixmap
from PySide6.QtWidgets import QDialog, QDialogButtonBox, QLabel, QVBoxLayout

from .. import DEVELOPER, HOMEPAGE, VERSION

ROOT = Path(__file__).resolve().parents[2]


def picture_path():
    """The loading picture: your own splash.png if there is one."""
    own = ROOT / "splash.png"
    return own if own.is_file() else ROOT / "rubedo" / "assets" / "loading_960.png"


class AboutDialog(QDialog):
    def __init__(self, parent=None):
        super().__init__(parent)
        self.setWindowTitle("About Rubedo")
        box = QVBoxLayout(self)
        box.setSpacing(8)
        picture = QLabel()
        pm = QPixmap(str(picture_path()))
        if not pm.isNull():
            ratio = self.devicePixelRatioF()
            pm = pm.scaled(round(360 * ratio), round(360 * ratio), Qt.KeepAspectRatio,
                           Qt.SmoothTransformation)
            pm.setDevicePixelRatio(ratio)
            picture.setPixmap(pm)
        picture.setAlignment(Qt.AlignCenter)
        box.addWidget(picture)
        self.made_by = QLabel(f'Made by <a href="{HOMEPAGE}" style="color:#ff6675">{DEVELOPER}</a>')
        self.made_by.setOpenExternalLinks(True)
        self.made_by.setTextInteractionFlags(Qt.TextBrowserInteraction)
        self.made_by.setToolTip(HOMEPAGE)
        font = self.made_by.font()
        font.setPointSizeF(font.pointSizeF() * 1.3)
        self.made_by.setFont(font)
        for label in (self.made_by, QLabel(f"Version {VERSION}")):
            label.setAlignment(Qt.AlignCenter)
            box.addWidget(label)
        buttons = QDialogButtonBox(QDialogButtonBox.Close)
        buttons.rejected.connect(self.reject)
        box.addWidget(buttons)
