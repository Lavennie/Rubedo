"""Video input, and the file types that can be opened."""
import cv2

IMAGE_EXT = (".png", ".jpg", ".jpeg", ".bmp", ".webp", ".tif", ".tiff")
VIDEO_EXT = (".mp4", ".mov", ".avi", ".mkv", ".webm", ".m4v", ".wmv", ".gif")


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
