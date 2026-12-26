"""Reads lyrics files and places the lines in time."""
import difflib
import importlib.util
import re
import unicodedata

import numpy as np

MARKER = re.compile(r"<([^<>]*)>")
LRC = re.compile(r"\[(\d+):(\d+(?:\.\d+)?)\]")


def parse(text):
    """[{singer, text, together, time}].

    <Name> switches the singer for all following text, a leading & means "sung at the same time
    as the line before", and LRC time stamps like [01:12.50] are used as they are."""
    lines, singer = [], None
    used_markers = bool(MARKER.search(text))
    for raw in text.splitlines():
        stamps = LRC.findall(raw)
        time = int(stamps[0][0]) * 60 + float(stamps[0][1]) if stamps else None
        raw = LRC.sub("", raw)
        if re.match(r"\s*\[(ar|ti|al|by|offset|length|re|ve|au):", raw, re.I):
            continue
        if re.fullmatch(r"\s*\[[^\]]*\]\s*", raw):      # section headings like [Chorus]
            continue
        parts = MARKER.split(raw)          # text, name, text, name, text ...
        for i, part in enumerate(parts):
            if i % 2:
                singer = part.strip() or singer
                continue
            part = part.strip()
            together = part.startswith("&")
            part = part.lstrip("& ").strip()
            if not part:
                continue
            name = singer or "Singer 1"
            if together and not used_markers and lines:
                name = "Singer 2" if lines[-1]["singer"] == "Singer 1" else "Singer 1"
            lines.append({"singer": name, "text": part, "together": together and bool(lines),
                          "time": time})
    return lines


def syllables(line):
    plain = "".join(c for c in unicodedata.normalize("NFKD", line.lower())
                    if not unicodedata.combining(c))
    count = len(re.findall(r"[aeiouyаеёиоуыэюяαεηιουω]+", plain))
    count += len(re.findall(r"[\u3040-\u30ff\u4e00-\u9fff\uac00-\ud7a3]", line))
    return max(1, count or len(plain.split()))


def _groups(lines):
    """Lines sung at the same time stay together."""
    groups = []
    for i, line in enumerate(lines):
        if line["together"] and groups:
            groups[-1].append(i)
        else:
            groups.append([i])
    return groups


def _spread(lines, start, end):
    """[(start, end)] in "singing time", shared by syllable count with a breath between lines."""
    groups = _groups(lines)
    weights = [max(syllables(lines[i]["text"]) for i in g) for g in groups]
    total = sum(w + 1.0 for w in weights)
    unit = (end - start) / total if total else 0
    times, x = [None] * len(lines), start
    for g, w in zip(groups, weights):
        for i in g:
            times[i] = (x, x + unit * w * syllables(lines[i]["text"]) / max(w, 1) if w else x)
        x += unit * (w + 1.0)
    return times


def align_linear(lines, start, end):
    return _spread(lines, start, end)


def voice_activity(samples, rate, step=0.02):
    """Guesses where somebody sings: energy in the voice band, favouring the middle of stereo."""
    hop, window = int(rate * step), int(rate * 0.046)
    count = max(0, (len(samples) - window) // hop)
    if count < 10:
        return np.zeros(0, bool)
    mid = (samples[:, 0].astype(np.float32) + samples[:, 1]) / 2
    side = (samples[:, 0].astype(np.float32) - samples[:, 1]) / 2
    taper = np.hanning(window).astype(np.float32)
    freqs = np.fft.rfftfreq(window, 1 / rate)
    band = (freqs > 250) & (freqs < 3500)
    level = np.empty(count, np.float32)
    for i in range(count):
        a = i * hop
        m = np.abs(np.fft.rfft(mid[a:a + window] * taper))[band]
        s = np.abs(np.fft.rfft(side[a:a + window] * taper))[band]
        level[i] = np.log1p(np.maximum(m - 0.8 * s, 0).sum())
    level = np.convolve(level, np.ones(9) / 9, mode="same")
    low, high = np.percentile(level, 10), np.percentile(level, 95)
    if high - low < 0.3:
        return np.ones(count, bool) if high > 1 else np.zeros(count, bool)
    active = level > low + 0.55 * (high - low)

    def clean(mask, value, shortest):
        edges = np.flatnonzero(np.diff(mask.astype(np.int8))) + 1
        for a, b in zip(np.r_[0, edges], np.r_[edges, len(mask)]):
            if mask[a] == value and b - a < shortest / step:
                mask[a:b] = not value
    clean(active, False, 0.25)
    clean(active, True, 0.2)
    return active


def align_audio(lines, samples, rate, start, end, step=0.02):
    """Spreads the lines over the parts that sound like singing, starting them on onsets.

    Returns (times, found). found is False when the sound gave nothing to go by."""
    part = samples[int(start * rate):int(end * rate)]
    active = voice_activity(part, rate, step)
    if len(active) == 0 or active.mean() < 0.03:
        return align_linear(lines, start, end), False
    sung = np.cumsum(active) * step
    onsets = (np.flatnonzero(np.diff(active.astype(np.int8)) == 1) + 1) * step
    if active[0]:
        onsets = np.r_[0.0, onsets]

    def real(x, side):
        i = min(len(sung) - 1, int(np.searchsorted(sung, x, side)))
        return i * step

    times = [(real(a, "right"), real(b, "left")) for a, b in _spread(lines, 0.0, float(sung[-1]))]
    previous = -1.0
    for group in _groups(lines):
        at = times[group[0]][0]
        near = onsets[(np.abs(onsets - at) < 1.2) & (onsets > previous + 0.3)] if len(onsets) else []
        new = float(near[np.argmin(np.abs(near - at))]) if len(near) else max(at, previous + 0.05)
        for i in group:
            times[i] = (new, max(times[i][1], new + 0.6))
        previous = new
    return [(start + a, min(end, start + b)) for a, b in times], True


def timed(lines, start, end):
    """For files that already carry time stamps."""
    times = []
    for i, line in enumerate(lines):
        a = line["time"] if line["time"] is not None else (times[-1][1] if times else start)
        later = [x["time"] for x in lines[i + 1:]
                 if x["time"] is not None and x["time"] > a + 1e-3 and not x["together"]]
        longest = max(1.5, syllables(line["text"]) * 0.45)
        times.append((a, min(later[0], a + longest + 2) if later else a + longest))
    return times


def whisper_available():
    return importlib.util.find_spec("faster_whisper") is not None


def recognise(path, model="small"):
    """[(word, start, end)] using the optional faster-whisper package (downloads a model once)."""
    from faster_whisper import WhisperModel
    segments, _ = WhisperModel(model, device="cpu", compute_type="int8").transcribe(
        str(path), word_timestamps=True, vad_filter=False)
    return [(w.word, w.start, w.end) for s in segments for w in (s.words or [])]


def _plain(word):
    return "".join(c for c in unicodedata.normalize("NFKD", word.lower()) if c.isalnum())


def align_words(lines, words, start, end):
    """Matches the lyrics against recognised words; unmatched lines are filled in between."""
    mine = [(_plain(w), i) for i, line in enumerate(lines) for w in line["text"].split() if _plain(w)]
    heard = [(_plain(w), a, b) for w, a, b in words if _plain(w)]
    found = {}
    matcher = difflib.SequenceMatcher(None, [w for w, _ in mine], [w for w, *_ in heard], autojunk=False)
    for a, b, n in matcher.get_matching_blocks():
        for k in range(n):
            line = mine[a + k][1]
            lo, hi = found.get(line, (heard[b + k][1], heard[b + k][2]))
            found[line] = (min(lo, heard[b + k][1]), max(hi, heard[b + k][2]))
    times = [found.get(i) for i in range(len(lines))]
    for i, line in enumerate(lines):
        if line["together"] and i and times[i - 1]:
            times[i] = (times[i - 1][0], times[i - 1][1])
    i = 0
    while i < len(lines):
        if times[i] is None:
            j = i
            while j < len(lines) and times[j] is None:
                j += 1
            lo = times[i - 1][1] if i else start
            hi = times[j][0] if j < len(lines) else end
            times[i:j] = _spread(lines[i:j], lo, max(lo + 0.5 * (j - i), hi))
            i = j
        i += 1
    return [(a, max(b, a + 0.4)) for a, b in times], len(found)


def to_track(track, lines, times):
    """Adds the lines to a lyrics track as text clips, one lane per singer."""
    from .model import Clip
    names = {s["name"]: i for i, s in enumerate(track.singers)}
    if not track.clips and len(track.singers) == 1 and lines and lines[0]["singer"] not in names:
        track.singers[0]["name"] = lines[0]["singer"]
        names = {lines[0]["singer"]: 0}
    for line in lines:
        if line["singer"] not in names:
            names[line["singer"]] = track.add_singer(line["singer"])
    made = []
    order = sorted(range(len(lines)), key=lambda i: times[i][0])
    for i in order:
        a, b = times[i]
        lane = names[lines[i]["singer"]]
        clip = Clip("text", a, max(0.1, b - a), name=lines[i]["text"], text=lines[i]["text"], lane=lane)
        before = [c for c in track.in_lane(lane)]
        if before and before[-1].end > clip.start:        # one singer cannot sing two lines at once
            last = before[-1]
            if clip.start - last.start > 0.2:
                last.duration = clip.start - last.start
            else:
                clip.start = last.end
        clip.start = track.free_start(clip, lane, clip.start)
        track.clips.append(clip)
        made.append(clip)
    track.sort()
    return made
