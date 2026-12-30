"""Where the picture comes from: a still image or a video."""
from pathlib import Path

import cv2
import numpy as np
from PySide6.QtCore import Qt
from PySide6.QtGui import QImageReader, QImage, QPainter

IMAGE_EXT = (".png", ".jpg", ".jpeg", ".bmp", ".webp", ".tif", ".tiff")
VIDEO_EXT = (".mp4", ".mov", ".avi", ".mkv", ".webm", ".m4v", ".wmv", ".gif")


def read_image(path):
    """Loads an image as RGB, honouring camera rotation. Transparency becomes black."""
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


class ImageSource:
    path = None

    def __init__(self, image):
        self.image = image
        self.size = (image.shape[1], image.shape[0])
        self._scaled = None

    def frame(self, t, size=None):
        if size is None or size == self.size:
            return self.image
        if self._scaled is None or self._scaled[0] != size:
            self._scaled = (size, cv2.resize(self.image, size, interpolation=cv2.INTER_AREA))
        return self._scaled[1]

    def clone(self):
        return ImageSource(self.image)


class VideoSource:
    def __init__(self, path):
        self.path = str(path)
        self._cap = cv2.VideoCapture(self.path)
        ok, first = self._cap.read() if self._cap.isOpened() else (False, None)
        if not ok:
            raise ValueError("This video could not be decoded.")
        fps = self._cap.get(cv2.CAP_PROP_FPS)
        self.fps = fps if 0 < fps <= 240 else 30.0
        self.count = int(self._cap.get(cv2.CAP_PROP_FRAME_COUNT))
        if self.count <= 0:          # some containers do not say
            self.count = 1
            while self._cap.grab():
                self.count += 1
        self.size = (first.shape[1], first.shape[0])
        self._index, self._frame = 0, cv2.cvtColor(first, cv2.COLOR_BGR2RGB)
        self._next = None            # index the decoder would read next; None = unknown

    @property
    def duration(self):
        return self.count / self.fps

    def _read(self, index):
        if self._next is None or not self._next <= index <= self._next + 90:
            self._cap.set(cv2.CAP_PROP_POS_FRAMES, index)
            self._next = index
        while self._next < index:
            self._cap.grab()
            self._next += 1
        ok, frame = self._cap.read()
        self._next += 1
        if not ok:                   # shorter than announced: hold the last good frame
            self._next = None
            return
        self._index, self._frame = index, cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)

    def frame(self, t, size=None):
        index = max(0, min(self.count - 1, int(t * self.fps + 1e-4)))
        if index != self._index:
            self._read(index)
        if size is None or size == self.size:
            return self._frame
        return cv2.resize(self._frame, size, interpolation=cv2.INTER_AREA)

    def clone(self):
        return VideoSource(self.path)


def open_source(path):
    if Path(path).suffix.lower() in VIDEO_EXT:
        return VideoSource(path)
    return ImageSource(read_image(path))
