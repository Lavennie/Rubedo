"""Writes the animation to a video, GIF or image sequence."""
import os
import subprocess
import tempfile
from pathlib import Path

import cv2
import imageio_ffmpeg

from .edit import sound
from .edit.model import walk

FORMATS = {
    "MP4 (H.264)": (".mp4", ["-c:v", "libx264", "-preset", "medium", "-crf", "{crf}",
                             "-pix_fmt", "yuv420p", "-movflags", "+faststart"]),
    "WebM (VP9)": (".webm", ["-c:v", "libvpx-vp9", "-b:v", "0", "-crf", "{crf}",
                             "-pix_fmt", "yuv420p", "-row-mt", "1"]),
    "MOV (ProRes)": (".mov", ["-c:v", "prores_ks", "-profile:v", "3", "-pix_fmt", "yuv422p10le"]),
    "AVI (MJPEG)": (".avi", ["-c:v", "mjpeg", "-q:v", "3", "-pix_fmt", "yuvj420p"]),
    "Animated GIF": (".gif", ["-vf", "split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse",
                              "-loop", "0"]),
    "PNG sequence": (".png", None),
}
QUALITY = {"High": 18, "Medium": 23, "Small file": 30}
# for single images and image sequences
IMAGE_FORMATS = {"PNG": ".png", "JPEG": ".jpg", "WebP": ".webp", "BMP": ".bmp", "TIFF": ".tif"}
IMAGE_QUALITY = {"High": 95, "Medium": 85, "Small file": 70}


AUDIO = {".mp4": "aac", ".webm": "libopus", ".mov": "aac", ".avi": "pcm_s16le"}


class Cancelled(Exception):
    pass


def frame_count(project):
    return max(1, round(project.duration * project.fps))


def output_size(project, percent):
    w, h = project.size
    # video codecs need even dimensions
    return (max(2, round(w * percent / 100) // 2 * 2), max(2, round(h * percent / 100) // 2 * 2))


def frame_range(project, span=None):
    """The numbers of the frames in span = (start, end) seconds; None: all of them."""
    total = frame_count(project)
    if span is None:
        return range(total)
    first = max(0, min(total - 1, round(span[0] * project.fps)))
    return range(first, max(first + 1, min(total, round(span[1] * project.fps))))


def encode(frame, ext, quality="High"):
    """An RGB frame as the bytes of an image file."""
    wanted = IMAGE_QUALITY[quality]
    options = {".jpg": [cv2.IMWRITE_JPEG_QUALITY, wanted], ".webp": [cv2.IMWRITE_WEBP_QUALITY, wanted]}
    ok, data = cv2.imencode(ext, cv2.cvtColor(frame, cv2.COLOR_RGB2BGR), options.get(ext, []))
    if not ok:
        raise IOError("Could not encode a frame")
    return data.tobytes()


def _protect(path, project):
    sources = [project.source.path] if project.source.path else []
    if project.timeline:
        sources = [c.path for c in walk(project.timeline.clips()) if c.path and os.path.isfile(c.path)]
    if path.exists() and any(os.path.samefile(path, s) for s in sources):
        raise ValueError("Choose another name: this would overwrite one of the source files.")


def _render(project, renderer, t, size, render_size):
    frame = renderer.render(project, t, render_size)
    if renderer.errors:
        name, msg = next(iter(renderer.errors.items()))
        raise RuntimeError(f"Effect '{name}' failed: {msg}")
    return frame[:size[1], :size[0]].copy(order="C")     # trim the odd pixel


def export_image(project, renderer, path, fmt, t, quality="High", percent=100):
    """Writes the picture at time t."""
    ext = IMAGE_FORMATS[fmt]
    path = Path(path).with_suffix(ext)
    _protect(path, project)
    size = (max(1, round(project.size[0] * percent / 100)), max(1, round(project.size[1] * percent / 100)))
    t = min(max(0, round(t * project.fps)), frame_count(project) - 1) / project.fps
    path.write_bytes(encode(_render(project, renderer, t, size, size), ext, quality))
    return path


def export(project, renderer, path, fmt, quality="High", percent=100,
           progress=lambda i, n: None, cancelled=lambda: False, audio=True, span=None):
    """A video, or (with an image format) one file per frame in a new folder."""
    ext, args = FORMATS[fmt] if fmt in FORMATS else (IMAGE_FORMATS[fmt], None)
    path = Path(path)
    size = output_size(project, percent)
    render_size = (max(size[0], round(project.size[0] * percent / 100)),
                   max(size[1], round(project.size[1] * percent / 100)))
    numbers = frame_range(project, span)
    total, start = len(numbers), numbers[0] / project.fps

    def frames():
        for done, i in enumerate(numbers, 1):
            if cancelled():
                raise Cancelled()
            yield _render(project, renderer, i / project.fps, size, render_size)
            progress(done, total)

    if args is None:
        folder = path.with_suffix("")
        folder.mkdir(parents=True, exist_ok=True)
        for i, frame in enumerate(frames()):
            (folder / f"{folder.name}_{i:05d}{ext}").write_bytes(encode(frame, ext, quality))
        return folder

    path = path.with_suffix(ext)
    _protect(path, project)
    fd, tmp = tempfile.mkstemp(suffix=ext, dir=path.parent)
    os.close(fd)
    args = [a.format(crf=QUALITY[quality]) for a in args]
    cmd = [imageio_ffmpeg.get_ffmpeg_exe(), "-y", "-loglevel", "error",
           "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{size[0]}x{size[1]}",
           "-r", str(project.fps), "-i", "-"]
    wav = None
    mixed = project.sound() if audio and ext in AUDIO else None
    if mixed is not None:
        handle, wav = tempfile.mkstemp(suffix=".wav")
        os.close(handle)
        sound.write_wav(wav, mixed[round(start * sound.RATE):])
        cmd += ["-i", wav, "-map", "0:v:0", "-map", "1:a:0", "-c:a", AUDIO[ext],
                "-t", f"{total / project.fps:.6f}"]
    elif audio and not project.timeline and project.source.path and ext in AUDIO:
        # "?" = only if the source video has sound
        cmd += ["-ss", f"{start:.6f}", "-i", project.source.path, "-map", "0:v:0", "-map", "1:a:0?",
                "-c:a", AUDIO[ext], "-t", f"{total / project.fps:.6f}"]
    else:
        cmd += ["-an"]
    cmd += [*args, tmp]
    flags = getattr(subprocess, "CREATE_NO_WINDOW", 0)
    log = tempfile.TemporaryFile()
    proc = None
    try:
        proc = subprocess.Popen(cmd, stdin=subprocess.PIPE, stderr=log, creationflags=flags)
        try:
            for frame in frames():
                proc.stdin.write(frame.tobytes())
            proc.stdin.close()
        except (BrokenPipeError, OSError):
            pass  # ffmpeg quit; its message is reported below
        if proc.wait() != 0:
            log.seek(0)
            raise RuntimeError("Encoder failed:\n" + log.read().decode(errors="replace")[-800:])
        os.replace(tmp, path)   # an existing file is only replaced on success
        return path
    finally:
        if proc and proc.poll() is None:
            proc.kill()
            proc.wait()
        if proc and not proc.stdin.closed:
            try:
                proc.stdin.close()
            except OSError:
                pass
        log.close()
        if wav and os.path.exists(wav):
            os.remove(wav)
        if os.path.exists(tmp):
            os.remove(tmp)
