"""Mixes the sound of the timeline (44.1 kHz stereo)."""
import json
import os
import subprocess
import wave

import imageio_ffmpeg
import numpy as np

from .model import walk

RATE = 44100
_cache = {}
_joined = {}


def decode(path):
    """int16 array (n, 2) of the sound in a media file; empty when it has none."""
    try:
        key = (path, os.path.getmtime(path), os.path.getsize(path))
    except OSError:
        return np.zeros((0, 2), np.int16)
    if key not in _cache:
        cmd = [imageio_ffmpeg.get_ffmpeg_exe(), "-v", "error", "-i", path, "-vn",
               "-f", "s16le", "-ac", "2", "-ar", str(RATE), "pipe:1"]
        done = subprocess.run(cmd, capture_output=True,
                              creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        data = done.stdout if done.returncode == 0 else b""
        _cache[key] = np.frombuffer(data[:len(data) // 4 * 4], np.int16).reshape(-1, 2)
    return _cache[key]


def cached(path):
    """The decoded sound if it was already read (for drawing waveforms)."""
    return next((v for k, v in _cache.items() if k[0] == path), None)


def forget():
    _cache.clear()
    _joined.clear()


def samples(clip):
    """The sound of a clip's media; a joined clip is the mix of what it holds."""
    if not clip.children:
        return decode(clip.path)
    length = clip.media_duration or clip.duration
    key = json.dumps([length] + [_describe(c) for c in clip.children])
    if key not in _joined:
        if len(_joined) >= 8:
            _joined.pop(next(iter(_joined)))
        mixed = _mix_clips(_lanes(clip.children), length)
        _joined[key] = np.zeros((0, 2), np.int16) if mixed is None else mixed
    return _joined[key]


def peek(clip):
    """The sound of a clip if it is cheap to get (for drawing waveforms), else None."""
    if not clip.children:
        return cached(clip.path)
    ready = all(cached(c.path) is not None for c in walk(clip.children)
                if c.kind in ("video", "audio") and c.path)
    return samples(clip) if ready else None


def _lanes(clips):
    """Groups of clips that share a lane (those are cross-faded where they cover each other)."""
    groups = {}
    for c in sorted(clips, key=lambda c: c.start):
        if c.kind in ("video", "audio"):
            groups.setdefault(c.lane, []).append(c)
    return list(groups.values())


def _groups(timeline):
    return [g for t in timeline.tracks if not t.muted and t.kind != "lyrics" for g in _lanes(t.clips)]


def audible(timeline):
    return [c for group in _groups(timeline) for c in group]


def _describe(c):
    return [c.kind, c.path, c.start, c.duration, c.lane, c.src_in, c.fade_in, c.fade_out, c.media_duration,
            [c.tracks[p].to_dict() for p in ("volume", "speed") if p in c.tracks],
            [_describe(x) for x in c.children]]


def signature(timeline, duration):
    """Changes whenever the mix would sound different."""
    return json.dumps([duration] + [[_describe(c) for c in g] for g in _groups(timeline)])


def _curve(clip, pid, times):
    track = clip.tracks.get(pid)
    if track is None or not track.animated:
        return np.full(len(times), track.value if track else 100.0, np.float32)
    coarse = np.arange(0, clip.duration + 0.02, 0.01)
    values = [clip.value(pid, x) for x in coarse]
    return np.interp(times, coarse, values).astype(np.float32)


def _mix_clips(groups, duration, only=None):
    total = int(round(duration * RATE))
    out = None
    for group in groups:
        for i, clip in enumerate(group):
            if only and clip.kind != only:
                continue
            data = samples(clip)
            first = int(round(clip.start * RATE))
            count = min(int(round(clip.duration * RATE)), total - first)
            if not len(data) or count <= 0:
                continue
            times = np.arange(count, dtype=np.float64) / RATE
            speed = _curve(clip, "speed", times) / 100
            position = (clip.src_in + np.concatenate(([0.0], np.cumsum(speed[:-1], dtype=np.float64)))
                        / RATE) * RATE
            inside = position < len(data) - 1
            if not inside.any():
                continue
            index = position[inside].astype(np.int64)
            frac = (position[inside] - index).astype(np.float32)[:, None]
            piece = data[index] * (1 - frac) + data[index + 1] * frac
            gain = _curve(clip, "volume", times) / 100
            if clip.fade_in > 0:
                gain *= np.clip(times / clip.fade_in, 0, 1)
            if clip.fade_out > 0:
                gain *= np.clip((clip.duration - times) / clip.fade_out, 0, 1)
            # cross-fade where clips of one lane cover each other
            if i and group[i - 1].end > clip.start + 1e-6:
                covered = min(group[i - 1].end, clip.end) - clip.start
                gain *= np.clip(times / covered, 0, 1)
            if i + 1 < len(group) and group[i + 1].start < clip.end - 1e-6:
                covered = clip.end - group[i + 1].start
                gain *= np.clip((clip.duration - times) / covered, 0, 1)
            if out is None:
                out = np.zeros((total, 2), np.float32)
            out[first:first + count][inside] += piece * gain[inside, None]
    if out is None:
        return None
    return np.clip(out, -32768, 32767).astype(np.int16)


def mix(timeline, duration, only=None):
    """int16 (n, 2) for the whole project, or None when there is no sound at all.

    only: "audio" or "video" limits the mix to those clips."""
    return _mix_clips(_groups(timeline), duration, only)


def write_wav(path, samples):
    with wave.open(str(path), "wb") as f:
        f.setnchannels(2)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(samples.tobytes())
