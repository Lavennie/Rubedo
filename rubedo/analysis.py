"""What the sound is doing at each moment, for effects that move with it.

The whole mix is measured once (60 times a second): 64 frequency bands from low to high, the overall
loudness, and where the beats fall. A project without sound gets a made-up demo beat instead, so that
sound effects can be tried out before any music is added."""
import numpy as np

from .edit import sound

FPS = 60
BANDS = 64
POINTS = 256                    # points of the waveform and the spectrum given to the shaders
HISTORY = 64                    # how many earlier spectra an effect can look back on
EVERY = 2                       # ... each this many sixtieths of a second apart
WINDOW = 2048


class Features:
    def __init__(self, samples, rate=sound.RATE, demo=False):
        self.demo = demo
        self.rate = rate
        mono = samples.astype(np.float32)
        if mono.ndim == 2:
            mono = mono.mean(axis=1)
        self.mono = mono / 32768.0
        count = max(1, int(np.ceil(len(mono) / rate * FPS)))
        self.duration = len(mono) / rate
        padded = np.concatenate([np.zeros(WINDOW // 2, np.float32), self.mono, np.zeros(WINDOW, np.float32)])
        window = np.hanning(WINDOW).astype(np.float32)
        freqs = np.fft.rfftfreq(WINDOW, 1 / rate)
        edges = np.geomspace(40, 14000, BANDS + 1)
        first = np.clip(np.searchsorted(freqs, edges[:-1]), 1, len(freqs) - 2)
        last = np.maximum(np.searchsorted(freqs, edges[1:]), first + 1)
        db = np.empty((count, BANDS), np.float32)
        rms = np.empty(count, np.float32)
        for start in range(0, count, 512):              # a block at a time keeps memory small
            index = (np.arange(start, min(count, start + 512)) * rate / FPS).astype(np.int64)
            frames = padded[index[:, None] + np.arange(WINDOW)]
            power = np.abs(np.fft.rfft(frames * window, axis=1)).astype(np.float32) ** 2
            total = np.concatenate([np.zeros((len(index), 1), np.float32), np.cumsum(power, axis=1)], axis=1)
            band = (total[:, last] - total[:, first]) / (last - first)
            db[start:start + len(index)] = 10 * np.log10(np.maximum(band, 1e-9))
            rms[start:start + len(index)] = np.sqrt((frames[:, 512:-512] ** 2).mean(axis=1))
        quiet = rms < 1e-3
        # loud parts of this very song reach the top, whatever its volume
        tilt = np.linspace(0, 12, BANDS, dtype=np.float32)    # high notes carry less energy
        db += tilt
        top = np.percentile(db[~quiet], 99.3) if (~quiet).any() else 0.0
        bands = np.clip((db - (top - 45)) / 45, 0, 1)
        bands[quiet] = 0
        flux = np.concatenate([[0.0], np.maximum(np.diff(bands[:, :20], axis=0), 0).mean(axis=1)])
        for i in range(1, count):                       # rise at once, fall gently
            bands[i] = np.maximum(bands[i], bands[i - 1] * 0.86)
        self.bands = bands.astype(np.float32)
        loud = np.percentile(rms[~quiet], 98) if (~quiet).any() else 1.0
        level = np.clip(rms / max(loud, 1e-4), 0, 1)
        for i in range(1, count):
            level[i] = max(level[i], level[i - 1] * 0.88)
        self.level = level.astype(np.float32)
        self.bass = self.bands[:, :14].mean(axis=1)
        self.mid = self.bands[:, 14:42].mean(axis=1)
        self.treble = self.bands[:, 42:].mean(axis=1)
        self.beat_times = self._beats(flux, quiet)

    @staticmethod
    def _beats(flux, quiet):
        """Moments where the low sounds jump clearly above what is usual around them."""
        found, last = [], -1.0
        half = FPS // 2
        for i in range(1, len(flux) - 1):
            around = flux[max(0, i - half):i + half]
            if quiet[i] or flux[i] < flux[i - 1] or flux[i] < flux[i + 1]:
                continue
            if flux[i] > max(0.02, around.mean() + 1.4 * around.std()) and i / FPS - last >= 0.24:
                last = i / FPS
                found.append(last)
        return np.array(found, np.float64)

    def at(self, t):
        """Everything an effect can know about the sound at time t (seconds)."""
        if self.demo and self.duration > 0:
            loops, t_in = divmod(max(0.0, t), self.duration)
        else:
            loops, t_in = 0, t
        i = int(t_in * FPS + 1e-4)
        inside = 0 <= i < len(self.level)
        beats = int(np.searchsorted(self.beat_times, t_in + 1e-4, side="right"))
        since = t_in - self.beat_times[beats - 1] if beats else 10.0
        return {
            "level": float(self.level[i]) if inside else 0.0,
            "bass": float(self.bass[i]) if inside else 0.0,
            "mid": float(self.mid[i]) if inside else 0.0,
            "treble": float(self.treble[i]) if inside else 0.0,
            "beat": float(np.exp(-since * 6.0)) if inside and beats else 0.0,
            "beats": beats + int(loops) * len(self.beat_times),
            "since": float(min(since, 10.0)),
        }

    def total(self, name, t):
        """The running total of at(t)[name] from 0 to t, in seconds (for speeds that follow sound)."""
        sums = self.__dict__.setdefault("_sums", {})
        if name not in sums:
            if name == "beat":
                times = np.arange(len(self.level)) / FPS
                count = np.searchsorted(self.beat_times, times + 1e-4, side="right")
                since = times - np.where(count, np.take(self.beat_times, np.maximum(count - 1, 0))
                                         if len(self.beat_times) else 0.0, 0.0)
                values = np.where(count, np.exp(-since * 6.0), 0.0)
            else:
                values = getattr(self, name)
            sums[name] = np.concatenate(([0.0], np.cumsum(values, dtype=np.float64) / FPS))
        table = sums[name]
        loops, t_in = (divmod(max(0.0, t), self.duration) if self.demo and self.duration > 0
                       else (0, max(0.0, t)))
        return float(loops * table[-1] + np.interp(t_in * FPS, np.arange(len(table)), table))

    def picture(self, t):
        """A small float image for the shaders: row 0 spectrum, row 1 waveform (-1..1),
        then the spectrum now and at earlier moments."""
        if self.demo and self.duration > 0:
            t = max(0.0, t) % self.duration
        out = np.zeros((2 + HISTORY, POINTS), np.float32)
        x = np.linspace(0, BANDS - 1, POINTS)
        low = x.astype(np.int64)
        high = np.minimum(low + 1, BANDS - 1)
        frac = (x - low).astype(np.float32)
        now = int(t * FPS + 1e-4)
        rows = now - np.arange(HISTORY) * EVERY
        good = (rows >= 0) & (rows < len(self.bands))
        past = self.bands[rows[good]]
        out[2:][good] = past[:, low] * (1 - frac) + past[:, high] * frac
        out[0] = out[2]
        # about 23 ms of the wave, begun where it rises through zero so that it stands still
        start = int(t * self.rate) - 512
        piece = np.zeros(1536, np.float32)
        a, b = max(0, start), min(len(self.mono), start + len(piece))
        if b > a:
            piece[a - start:b - start] = self.mono[a:b]
        rising = np.nonzero((piece[1:512] >= 0) & (piece[:511] < 0))[0]
        offset = int(rising[0]) if len(rising) else 256
        out[1] = np.clip(piece[offset:offset + POINTS * 4].reshape(POINTS, 4).mean(axis=1) * 1.4, -1, 1)
        return out


def demo_samples(seconds=8.0, rate=sound.RATE):
    """A little 120 beats-a-minute tune: kick, hat, bass and melody."""
    t = np.arange(int(seconds * rate)) / rate
    rng = np.random.default_rng(3)
    beat = t % 0.5
    kick = np.sin(2 * np.pi * (48 * beat + 6 * (1 - np.exp(-beat * 30)))) * np.exp(-beat * 9)
    hat = rng.standard_normal(len(t)) * np.exp(-((t + 0.25) % 0.5) * 45) * 0.22
    step = (t / 0.25).astype(np.int64)
    notes = np.array([220, 262, 330, 392, 440, 392, 330, 262, 196, 247, 294, 370, 392, 370, 294, 247])
    note = notes[step % len(notes)]
    melody = (np.sin(2 * np.pi * note * t) + 0.4 * np.sin(4 * np.pi * note * t)) * np.exp(-(t % 0.25) * 7) * 0.3
    bass = np.sin(2 * np.pi * np.where((t % 4) < 2, 55.0, 49.0) * t) * 0.22
    mix = (kick * 0.8 + hat + melody + bass) * 0.6
    return (np.clip(mix, -1, 1) * 32767).astype(np.int16)


_cache = {}
_demo = None


def demo():
    global _demo
    if _demo is None:
        _demo = Features(demo_samples(), demo=True)
    return _demo


def for_project(project):
    """The measured sound of a project; the demo beat when it has none."""
    timeline = getattr(project, "timeline", None)
    if timeline is None or not sound.audible(timeline):
        return demo()
    key = sound.signature(timeline, project.duration)
    if key not in _cache:
        mixed = project.sound()
        while len(_cache) >= 3:
            _cache.pop(next(iter(_cache)), None)
        _cache[key] = demo() if mixed is None or not np.any(mixed) else Features(mixed)
    return _cache[key]


def forget():
    _cache.clear()
