"""Sound during preview playback (Qt Multimedia)."""
from PySide6.QtCore import QUrl

try:
    from PySide6.QtMultimedia import QMediaPlayer, QAudioOutput
except ImportError:      # no multimedia support: the preview is simply silent
    QMediaPlayer = None


class AudioPlayer:
    def __init__(self, parent):
        self.player = self.output = None
        self.path = None
        if QMediaPlayer:
            self.player = QMediaPlayer(parent)
            self.output = QAudioOutput(parent)
            self.player.setAudioOutput(self.output)

    def play(self, path, t):
        if not self.player or not path:
            return
        if path != self.path:
            self.path = path
            self.player.setSource(QUrl.fromLocalFile(str(path)))
        self.player.setPosition(int(t * 1000))
        self.player.play()

    def sync(self, t):
        """Keeps sound and picture together after jumps, loops and slow frames."""
        if not self.player or not self.path:
            return
        length = self.player.duration()
        if length > 0 and t * 1000 >= length:
            return
        if abs(self.player.position() - t * 1000) > 250:
            self.player.setPosition(int(t * 1000))
        if self.player.playbackState() != QMediaPlayer.PlayingState:
            self.player.play()

    def stop(self):
        if self.player:
            self.player.pause()

    def forget(self):
        """Lets go of the file, so it can be rewritten."""
        if self.player:
            self.player.stop()
            self.player.setSource(QUrl())
        self.path = None
