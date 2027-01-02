"""Help > About Rubedo: the picture of the loading screen, the version and who made it."""
from pathlib import Path

from PySide6.QtCore import Qt
from PySide6.QtGui import QPixmap
from PySide6.QtWidgets import QDialog, QDialogButtonBox, QLabel, QVBoxLayout

from .. import CONTACT, DEVELOPER, HOMEPAGE, ISSUES, VERSION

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
        link = '<a href="{}" style="color:#ff6675">{}</a>'
        self.feedback = QLabel("Found a problem or have an idea for a feature?<br>"
                               f"Open an issue on {link.format(ISSUES, 'GitHub')} or write to<br>"
                               f"{link.format('mailto:' + CONTACT, CONTACT)}")
        self.feedback.setAlignment(Qt.AlignCenter)
        self.feedback.setOpenExternalLinks(True)
        self.feedback.setTextInteractionFlags(Qt.TextBrowserInteraction)   # the address can be copied
        self.feedback.linkHovered.connect(
            lambda url: self.feedback.setToolTip(url.removeprefix("mailto:")))
        box.addSpacing(6)
        box.addWidget(self.feedback)
        buttons = QDialogButtonBox(QDialogButtonBox.Close)
        buttons.rejected.connect(self.reject)
        box.addWidget(buttons)
