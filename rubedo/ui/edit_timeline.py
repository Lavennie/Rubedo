"""The multi-track timeline of the video editor."""
import math

from PySide6.QtCore import Qt, QPointF, QRectF
from PySide6.QtWidgets import QApplication
from PySide6.QtGui import QPainter, QPen, QColor, QPolygonF
from PySide6.QtWidgets import QWidget, QScrollBar, QGridLayout, QMenu

from .. import themes
from .timeline import MARK_STRIP
from ..edit import sound
from ..edit.model import covering, covered, shared_transition

HEADER = 190
EDGE = 7
STRETCH_KEYS = Qt.ControlModifier | Qt.AltModifier | Qt.ShiftModifier    # held on a clip end
SNAP = 8
HEIGHTS = {"video": 46, "audio": 42, "lyrics": 28}


class TimelineView(QWidget):
    def __init__(self, page):
        super().__init__()
        self.page, self.doc = page, page.doc
        self.scale = 80.0          # pixels per second
        self.offset = 0.0          # seconds at the left edge
        self.vscroll = 0
        self.drag = None
        self.hover = None          # (clip, part)
        self.peaks = {}
        self.setMouseTracking(True)
        self.setAcceptDrops(True)
        self.setFocusPolicy(Qt.ClickFocus)
        self.setMinimumHeight(150)

    # -- geometry ------------------------------------------------------------------
    @property
    def timeline(self):
        return self.doc.project.timeline

    @property
    def ruler(self):
        return self.fontMetrics().height() + 12

    def on_mark_strip(self, pos):
        return pos.x() >= HEADER and self.ruler - MARK_STRIP <= pos.y() < self.ruler

    def start_mark(self, x):
        """Drag along the ruler to loop a part in the preview."""
        self.drag = ("mark", self.t_of(x))
        clips = self.page.clip_doc           # only one part is looped at a time
        if clips.mark:
            clips.mark = None
            clips.changed.emit()
        self.doc.mark = None
        self.doc.changed.emit()

    def rows(self):
        """[(track, lane, top, height)] in screen coordinates."""
        out, y = [], self.ruler - self.vscroll
        for track in self.timeline.tracks if self.timeline else []:
            h = max(HEIGHTS[track.kind], self.fontMetrics().height() + 12)
            for lane in range(track.lanes()):
                out.append((track, lane, y, h))
                y += h
            y += 3
        return out

    def content_height(self):
        rows = self.rows()
        return (rows[-1][2] + rows[-1][3] + self.vscroll - self.ruler + 30) if rows else 0

    def row_at(self, y):
        return next((r for r in self.rows() if r[2] <= y < r[2] + r[3]), None)

    def x_of(self, t):
        return HEADER + (t - self.offset) * self.scale

    def t_of(self, x):
        return max(0.0, self.doc.snap((x - HEADER) / self.scale + self.offset))

    def visible_seconds(self):
        return max(0.1, (self.width() - HEADER) / self.scale)

    def clip_rect(self, clip, row):
        x = self.x_of(clip.start)
        return QRectF(x, row[2] + 1, max(3.0, clip.duration * self.scale), row[3] - 2)

    def clip_at(self, pos):
        """(clip, track, part) under the mouse; part is start, end or body."""
        row = self.row_at(pos.y())
        if not row or pos.x() < HEADER:
            return None, None, None
        track, lane = row[0], row[1]
        clips = sorted((c for c in track.clips if c.lane == lane), key=lambda c: c.start, reverse=True)
        for clip in clips:                  # ends first: they stay reachable under a covering clip
            rect = self.clip_rect(clip, row)
            edge = min(EDGE, rect.width() / 3)
            if rect.left() - 2 <= pos.x() <= rect.left() + edge:
                return clip, track, "start"
            if rect.right() - edge <= pos.x() <= rect.right() + 2:
                return clip, track, "end"
        for clip in clips:
            rect = self.clip_rect(clip, row)
            if rect.left() <= pos.x() <= rect.right():
                return clip, track, "body"
        return None, None, None

    def buttons(self, track, top):
        """[(rect, letter, attribute)] of a track header."""
        out, x = [], HEADER - 8
        wanted = [("H", "hidden")] if track.kind != "audio" else []
        if track.kind != "lyrics":
            wanted.append(("M", "muted"))
        for letter, attr in wanted:
            x -= 22
            out.append((QRectF(x, top + 5, 19, 19), letter, attr))
        return out

    # -- zoom and scroll ---------------------------------------------------------------
    def zoom(self, factor, at=None):
        at = self.doc.time if at is None else at
        x = self.x_of(at)
        if not HEADER <= x <= self.width():
            x = HEADER + (self.width() - HEADER) / 2
        self.scale = max(1.0, min(1000.0, self.scale * factor))
        self.offset = max(0.0, at - (x - HEADER) / self.scale)
        self.page.update_scrollbars()
        self.update()

    def fit(self):
        self.offset = 0.0
        length = max(self.doc.project.duration, 1.0)
        self.scale = max(1.0, min(1000.0, (self.width() - HEADER - 30) / length))
        self.page.update_scrollbars()
        self.update()

    def follow(self):
        """Keeps the playhead on screen while playing."""
        x = self.x_of(self.doc.time)
        if x > self.width() - 20 or x < HEADER:
            self.offset = max(0.0, self.doc.time - self.visible_seconds() * 0.1)
            self.page.update_scrollbars()
            self.update()

    def wheelEvent(self, e):
        delta = e.angleDelta().y() or e.angleDelta().x()
        if e.modifiers() & Qt.ControlModifier:
            self.zoom(1.0015 ** delta, (e.position().x() - HEADER) / self.scale + self.offset)
        elif e.modifiers() & Qt.ShiftModifier:
            self.offset = max(0.0, self.offset - delta / 1200 * self.visible_seconds())
        else:
            self.vscroll = max(0, min(max(0, self.content_height() - self.height() + self.ruler),
                                      self.vscroll - delta // 3))
        self.page.update_scrollbars()
        self.update()
        e.accept()

    def resizeEvent(self, e):
        super().resizeEvent(e)
        self.page.update_scrollbars()

    # -- painting -----------------------------------------------------------------------
    def waveform(self, clip):
        samples = sound.peek(clip)
        if samples is None or not len(samples):
            return None
        key = (clip.path, id(samples))
        if key not in self.peaks:
            block = sound.RATE // 50
            n = len(samples) // block
            if not n:
                return None
            data = abs(samples[:n * block, 0].astype("int32")).reshape(n, block)
            if len(self.peaks) > 64:
                self.peaks.clear()
            self.peaks[key] = data.max(axis=1) / 32768
        return self.peaks[key]

    def paint_clip(self, p, clip, track, row):
        rect = self.clip_rect(clip, row)
        if rect.right() < HEADER or rect.left() > self.width():
            return
        selected = clip.uid in self.doc.clip_sel
        color = themes.c(f"clip_{clip.kind}")
        if track.kind == "lyrics" and track.singers:
            color = color.lighter(100 + 12 * (clip.lane % 3))
        if track.muted and clip.kind == "audio" or track.hidden:
            color.setAlpha(80)
        if self.hover and self.hover[0] is clip:
            color = color.lighter(120)
        p.setBrush(color)
        p.setPen(QPen(themes.c("key_selected") if selected else color.darker(160), 2 if selected else 1))
        p.drawRoundedRect(rect, 4, 4)
        inner = rect.adjusted(1, 1, -1, -1)
        peaks = self.waveform(clip) if clip.kind == "audio" else None
        if peaks is not None:
            p.setPen(QPen(QColor(255, 255, 255, 110), 1))
            x0, x1 = int(max(inner.left(), HEADER)), int(min(inner.right(), self.width()))
            for x in range(x0, x1, 2):
                i = int(clip.source_time((x - rect.left()) / self.scale) * 50)
                if 0 <= i < len(peaks):
                    h = peaks[i] * inner.height() / 2
                    p.drawLine(QPointF(x, inner.center().y() - h), QPointF(x, inner.center().y() + h))
        # fades
        p.setPen(QPen(QColor(255, 255, 255, 190), 1))
        if clip.fade_in > 0:
            p.drawLine(QPointF(rect.left(), rect.bottom()),
                       QPointF(rect.left() + clip.fade_in * self.scale, rect.top()))
        if clip.fade_out > 0:
            p.drawLine(QPointF(rect.right() - clip.fade_out * self.scale, rect.top()),
                       QPointF(rect.right(), rect.bottom()))
        if clip.transition and not covered(track.clips, clip):
            w = min(clip.transition_len, clip.duration) * self.scale
            p.setBrush(QColor(255, 255, 255, 70))
            p.setPen(Qt.NoPen)
            p.drawPolygon(QPolygonF([QPointF(rect.left(), rect.top()), QPointF(rect.left() + w, rect.top()),
                                     QPointF(rect.left(), rect.bottom())]))
        if clip.transition_out and not covering(track.clips, clip):
            w = min(clip.transition_out_len, clip.duration) * self.scale
            p.setBrush(QColor(255, 255, 255, 70))
            p.setPen(Qt.NoPen)
            p.drawPolygon(QPolygonF([QPointF(rect.right(), rect.top()), QPointF(rect.right() - w, rect.top()),
                                     QPointF(rect.right(), rect.bottom())]))
        text = clip.text.replace("\n", " ") if clip.kind == "text" else clip.name
        if clip.children:
            text = "⛓ " + text
        space = inner.adjusted(max(4.0, HEADER - inner.left()), 0, -4, 0)
        speed = clip.time_scale()
        if speed is None or abs(speed - 100) >= 0.5:         # the time scale is never cut off
            label = "varying speed" if speed is None else f"{speed:.0f}%"
            fm = p.fontMetrics()
            width = fm.horizontalAdvance(label) + 8
            if space.width() >= width:
                box = QRectF(space.left(), space.center().y() - fm.height() / 2, width, fm.height())
                p.setPen(Qt.NoPen)
                p.setBrush(QColor(0, 0, 0, 160))
                p.drawRoundedRect(box, 3, 3)
                p.setPen(QColor("#ffffff"))
                p.drawText(box, Qt.AlignCenter, label)
                space.setLeft(box.right() + 5)
        if space.width() > 14:
            p.setPen(QColor("#ffffff") if color.lightness() < 170 else QColor("#111111"))
            p.drawText(space, Qt.AlignVCenter | Qt.AlignLeft,
                       p.fontMetrics().elidedText(text, Qt.ElideRight, int(space.width())))

    def paint_overlap(self, p, first, second, top, h):
        """The covered part of two clips: the transition between them."""
        area = QRectF(self.x_of(second.start), top + 1,
                      (min(first.end, second.end) - second.start) * self.scale, h - 2)
        p.setBrush(QColor(255, 255, 255, 55))
        p.setPen(QPen(QColor(255, 255, 255, 220), 1))
        p.drawRect(area)
        p.drawLine(area.topLeft(), area.bottomRight())
        p.drawLine(area.bottomLeft(), area.topRight())
        if area.width() > 50 and second.kind != "audio":
            effect = self.page.transitions.get(shared_transition(first, second)[0])
            if effect:
                label = p.fontMetrics().elidedText(effect.name, Qt.ElideRight, int(area.width()) - 6)
                box = QRectF(0, 0, p.fontMetrics().horizontalAdvance(label) + 8, p.fontMetrics().height())
                box.moveCenter(area.center())
                p.fillRect(box, QColor(0, 0, 0, 150))
                p.setPen(QColor("#ffffff"))
                p.drawText(box, Qt.AlignCenter, label)

    def paintEvent(self, _):
        p = QPainter(self)
        p.setRenderHint(QPainter.Antialiasing)
        p.fillRect(self.rect(), themes.c("timeline"))
        themes.paint_background(p, self.rect(), "timeline")
        if not self.timeline:
            p.setPen(themes.c("muted"))
            p.drawText(self.rect(), Qt.AlignCenter,
                       "Create a new project (Ctrl+N), open a file, or drop media here")
            return
        fm = p.fontMetrics()
        rows = self.rows()
        p.save()
        p.setClipRect(QRectF(0, self.ruler, self.width(), self.height() - self.ruler))
        for track, lane, top, h in rows:
            band = themes.c("row")
            band.setAlpha(28)
            p.fillRect(QRectF(HEADER, top, self.width() - HEADER, h - 1), band)
            p.fillRect(QRectF(0, top, HEADER - 2, h - 1), themes.c("panel"))
            p.setPen(themes.c("text"))
            if lane == 0:
                title = track.name
                p.drawText(QRectF(6, top, HEADER - 56, h), Qt.AlignVCenter,
                           fm.elidedText(title, Qt.ElideRight, HEADER - (130 if track.singers else 56)))
                for rect, letter, attr in self.buttons(track, top):
                    on = getattr(track, attr)
                    p.setBrush(themes.c("accent") if on else themes.c("button"))
                    p.setPen(QPen(themes.c("border"), 1))
                    p.drawRoundedRect(rect, 3, 3)
                    p.setPen(themes.c("highlight_text") if on else themes.c("muted"))
                    p.drawText(rect, Qt.AlignCenter, letter)
            if track.kind == "lyrics" and lane < len(track.singers):
                singer = track.singers[lane]
                right = HEADER - (36 if lane == 0 else 6)
                space = QRectF(right - 92, top, 92, h)
                p.setPen(QColor(singer["color"]) if QColor(singer["color"]).lightness() > 90
                         or themes.c("panel").lightness() > 128 else themes.c("text"))
                p.drawText(space, Qt.AlignVCenter | Qt.AlignRight,
                           fm.elidedText(singer["name"], Qt.ElideRight, 92))
        p.setClipRect(QRectF(HEADER, self.ruler, self.width() - HEADER, self.height() - self.ruler))
        for track, lane, top, h in rows:
            ordered = sorted((c for c in track.clips if c.lane == lane), key=lambda c: c.start)
            for clip in ordered:
                self.paint_clip(p, clip, track, (track, lane, top, h))
            for first, second in zip(ordered, ordered[1:]):
                if second.start < first.end - 1e-6:
                    self.paint_overlap(p, first, second, top, h)
        if self.drag and self.drag[0] == "band" and self.drag[4]:
            outline = themes.c("accent")
            p.setPen(QPen(outline, 1))
            outline.setAlpha(60)
            p.setBrush(outline)
            p.drawRect(self.band_rect())
        p.restore()
        # ruler
        p.fillRect(QRectF(0, 0, self.width(), self.ruler), themes.c("panel"))
        step = next((s for s in (0.1, 0.25, 0.5, 1, 2, 5, 10, 15, 30, 60, 120, 300, 600)
                     if s * self.scale >= 62), 1200)
        for i in range(math.floor(self.offset / step), int((self.offset + self.visible_seconds()) / step) + 2):
            x = self.x_of(i * step)
            if x < HEADER:
                continue
            p.setPen(themes.c("grid"))
            p.drawLine(QPointF(x, self.ruler - 7), QPointF(x, self.ruler))
            p.setPen(themes.c("text"))
            seconds = round(i * step, 2)
            label = f"{int(seconds // 60)}:{seconds % 60:04.1f}" if seconds >= 60 else f"{seconds:g}s"
            p.drawText(QPointF(x + 3, self.ruler - 8), label)
        p.setPen(themes.c("text"))
        p.drawText(8, self.ruler - 8, f"{self.doc.time:.2f} / {self.doc.project.duration:.2f} s")
        p.setClipRect(QRectF(HEADER, 0, self.width() - HEADER, self.height()))
        strip = QColor(themes.c("mark"))
        strip.setAlpha(35)
        p.fillRect(QRectF(HEADER, self.ruler - MARK_STRIP, self.width() - HEADER, MARK_STRIP - 1), strip)
        if self.doc.mark:
            x0, x1 = (self.x_of(t) for t in self.doc.mark)
            p.fillRect(QRectF(x0, 0, x1 - x0, self.height()), themes.c("mark"))
            strip.setAlpha(230)
            p.fillRect(QRectF(x0, self.ruler - MARK_STRIP, x1 - x0, MARK_STRIP - 1), strip)
        x = self.x_of(self.doc.project.duration)
        p.setPen(QPen(themes.c("muted"), 1, Qt.DashLine))
        p.drawLine(QPointF(x, 0), QPointF(x, self.height()))
        x = self.x_of(self.doc.time)
        p.setPen(QPen(themes.c("playhead"), 2))
        p.drawLine(QPointF(x, 0), QPointF(x, self.height()))

    # -- mouse ----------------------------------------------------------------------------
    def select(self, uids):
        self.doc.clip_sel = uids
        self.doc.changed.emit()

    # -- selecting by dragging over empty space ------------------------------------
    def band_rect(self):
        _, anchor, to, _, _ = self.drag
        a = QPointF(self.x_of(anchor[0]), anchor[1] - self.vscroll)
        return QRectF(a, to).normalized()

    def drag_band(self, pos):
        _, anchor, _, kept, moved = self.drag
        start = QPointF(self.x_of(anchor[0]), anchor[1] - self.vscroll)
        moved = moved or (pos - start).manhattanLength() >= QApplication.startDragDistance()
        to = QPointF(max(float(HEADER), pos.x()), max(float(self.ruler), pos.y()))
        self.drag = ("band", anchor, to, kept, moved)
        if not moved:
            return
        area = self.band_rect().adjusted(-1, -1, 1, 1)     # a level drag counts too
        inside = [c.uid for row in self.rows() for c in row[0].clips
                  if c.lane == row[1] and self.clip_rect(c, row).intersects(area)]
        chosen = kept + [u for u in inside if u not in kept]
        if chosen != self.doc.clip_sel:
            self.select(chosen)
        self.update()

    def mousePressEvent(self, e):
        pos = e.position()
        if not self.timeline:
            return
        if e.button() == Qt.MiddleButton:
            self.drag = ("pan", pos.x(), self.offset)
            return
        if pos.y() < self.ruler:
            if e.button() == Qt.LeftButton and pos.x() >= HEADER:
                if e.modifiers() & Qt.ShiftModifier or self.on_mark_strip(pos):
                    self.start_mark(pos.x())
                else:
                    self.drag = ("scrub",)
                    self.doc.scrubbing = True
                    self.doc.set_time(self.t_of(pos.x()))
            return
        if pos.x() < HEADER:
            row = self.row_at(pos.y())
            if row and row[1] == 0 and e.button() == Qt.LeftButton:
                for rect, _, attr in self.buttons(row[0], row[2]):
                    if rect.contains(pos):
                        setattr(row[0], attr, not getattr(row[0], attr))
                        self.page.done()
            return
        clip, track, part = self.clip_at(pos)
        sel = list(self.doc.clip_sel)
        if not clip:
            if e.button() == Qt.LeftButton:         # a click moves the playhead, a drag selects
                kept = sel if e.modifiers() & (Qt.ControlModifier | Qt.ShiftModifier) else []
                if not kept:
                    self.select([])
                anchor = ((pos.x() - HEADER) / self.scale + self.offset, pos.y() + self.vscroll)
                self.drag = ("band", anchor, pos, kept, False)
            return
        stretching = part != "body" and bool(e.modifiers() & STRETCH_KEYS)
        # Ctrl or Shift held and released again on an end without dragging still adds or removes
        self.end_click = (clip.uid, sel) if stretching and e.modifiers() & (
            Qt.ControlModifier | Qt.ShiftModifier) else None
        toggle = not stretching and bool(e.modifiers() & (Qt.ControlModifier | Qt.ShiftModifier))
        if e.button() == Qt.RightButton:
            if clip.uid not in sel:
                self.select([clip.uid])
            return
        if e.button() != Qt.LeftButton:
            return
        if toggle:
            self.select([u for u in sel if u != clip.uid] if clip.uid in sel else sel + [clip.uid])
            if clip.uid not in self.doc.clip_sel:
                return
        elif clip.uid not in sel:
            self.select([clip.uid])
        else:                                  # make it the primary one
            self.select([u for u in sel if u != clip.uid] + [clip.uid])
        self.doc.interacting = True
        if stretching:
            self.drag = ("stretch", clip, part, self.page.stretch_state(clip), False, pos.x())
        elif part == "body":
            moving = [c for c in self.timeline.clips() if c.uid in self.doc.clip_sel]
            self.drag = ("move", clip, pos.x(), {c: c.start for c in moving},
                         {c: (self.timeline.find(c.uid)[0], c.lane) for c in moving}, False)
        else:
            self.drag = ("trim", clip, part, self.page.trim_state(clip))

    def snap_points(self, moving):
        points = [0.0, self.doc.time]
        points += [t for c in self.timeline.clips() if c not in moving for t in (c.start, c.end)]
        return points

    def snapped(self, t, points):
        best = min(points, key=lambda x: abs(x - t), default=None)
        return best if best is not None and abs(best - t) * self.scale <= SNAP else None

    def mouseMoveEvent(self, e):
        pos = e.position()
        if not self.timeline:
            return
        if not self.drag:
            clip, _, part = self.clip_at(pos)
            self.setCursor(Qt.IBeamCursor if self.on_mark_strip(pos) else Qt.ArrowCursor if not clip else
                           Qt.OpenHandCursor if part == "body" else
                           Qt.SplitHCursor if e.modifiers() & STRETCH_KEYS else Qt.SizeHorCursor)
            new = (clip, part) if clip else None
            if new != self.hover:
                self.hover = new
                self.update()
            return
        kind = self.drag[0]
        if kind == "pan":
            self.offset = max(0.0, self.drag[2] - (pos.x() - self.drag[1]) / self.scale)
            self.page.update_scrollbars()
            self.update()
        elif kind == "scrub":
            self.doc.set_time(self.t_of(pos.x()))
        elif kind == "mark":
            a, b = sorted((self.drag[1], self.t_of(pos.x())))
            self.doc.mark = (a, b) if b - a >= 1 / self.doc.project.fps else None
            self.doc.changed.emit()
        elif kind == "move":
            self.move_clips(pos)
        elif kind == "band":
            self.drag_band(pos)
        elif kind == "stretch":
            _, clip, edge, state, moved, x0 = self.drag
            if not moved and abs(pos.x() - x0) < 3:
                return
            self.drag = ("stretch", clip, edge, state, True, x0)
            t = self.t_of(pos.x())
            snapped = self.snapped(t, self.snap_points(list(state)))
            self.page.stretch(clip, edge, t if snapped is None else snapped, state)
        else:
            _, clip, edge, state = self.drag
            t = self.t_of(pos.x())
            snapped = self.snapped(t, self.snap_points([clip]))
            self.page.trim(clip, edge, t if snapped is None else snapped, state)

    def move_clips(self, pos):
        _, clip, x0, starts, homes, moved = self.drag
        if not moved and abs(pos.x() - x0) < 4 and (row := self.row_at(pos.y())) \
                and (row[0], row[1]) == homes[clip]:
            return
        dt = self.doc.snap((pos.x() - x0) / self.scale)
        points = self.snap_points(list(starts))
        for edge in (starts[clip] + dt, starts[clip] + dt + clip.duration):
            target = self.snapped(edge, points)
            if target is not None:
                dt += target - edge
                break
        dt = max(dt, -min(starts.values()))
        for c, start in starts.items():
            c.start = start + dt
        if len(starts) == 1:                    # a single clip can change track
            row = self.row_at(pos.y())
            current = self.timeline.find(clip.uid)[0]
            if row and row[0].accepts(clip.kind):
                track, lane = row[0], row[1]
                if track is not current:
                    current.clips.remove(clip)
                    track.clips.append(clip)
                clip.lane = lane
        self.drag = ("move", clip, x0, starts, homes, True)
        self.doc.changed.emit()

    def mouseReleaseEvent(self, e):
        if not self.drag:
            return
        kind = self.drag[0]
        self.drag_moved_band = kind == "band" and self.drag[4]
        self.drag_moved_stretch = kind == "stretch" and self.drag[4]
        if kind == "move" and self.drag[5]:
            self.page.settle(list(self.drag[3]))
        self.drag = None
        if kind == "scrub":
            self.doc.scrubbing = False
        if kind == "band" and not self.drag_moved_band:
            self.doc.set_time(self.t_of(e.position().x()))
        if kind == "stretch" and not self.drag_moved_stretch and self.end_click:
            uid, sel = self.end_click
            self.doc.clip_sel = [u for u in sel if u != uid] if uid in sel else sel + [uid]
        if kind in ("move", "trim", "stretch"):
            self.doc.interacting = False
            self.page.done()
        self.update()

    def mouseDoubleClickEvent(self, e):
        clip, track, _ = self.clip_at(e.position())
        if clip and clip.kind == "text":
            self.drag = None
            self.doc.interacting = False
            self.page.focus_text()
            return
        row = self.row_at(e.position().y())
        if row and e.position().x() < HEADER:
            track, lane = row[0], row[1]
            if track.kind == "lyrics" and e.position().x() > HEADER - 130:
                self.page.rename_singer(track, lane)
            else:
                self.page.rename_track(track)

    def contextMenuEvent(self, e):
        if not self.timeline or self.drag:
            return
        pos = QPointF(e.pos())
        if pos.y() < self.ruler:
            if self.doc.mark:
                menu = QMenu(self)
                menu.addAction("Stop looping the marked part", self.page.window.clear_mark)
                menu.exec(e.globalPos())
            return
        clip, track, _ = self.clip_at(pos)
        if clip:
            self.page.clip_menu(e.globalPos(), clip)
        else:
            row = self.row_at(pos.y())
            self.page.track_menu(e.globalPos(), row[0] if row else None, row[1] if row else 0,
                                 self.t_of(pos.x()) if pos.x() >= HEADER else None)

    def leaveEvent(self, _):
        self.hover = None
        self.update()

    def dragEnterEvent(self, e):
        if e.mimeData().hasUrls():
            e.acceptProposedAction()

    def dragMoveEvent(self, e):
        e.acceptProposedAction()

    def dropEvent(self, e):
        paths = [u.toLocalFile() for u in e.mimeData().urls() if u.isLocalFile()]
        pos = e.position()
        row = self.row_at(pos.y())
        e.acceptProposedAction()
        self.page.add_files(paths, row[0] if row else None,
                            self.t_of(pos.x()) if pos.x() >= HEADER else None)


class TimelinePanel(QWidget):
    """The view with its two scroll bars."""

    def __init__(self, page):
        super().__init__()
        self.view = TimelineView(page)
        self.h, self.v = QScrollBar(Qt.Horizontal), QScrollBar(Qt.Vertical)
        grid = QGridLayout(self)
        grid.setContentsMargins(0, 0, 0, 0)
        grid.setSpacing(0)
        grid.addWidget(self.view, 0, 0)
        grid.addWidget(self.v, 0, 1)
        grid.addWidget(self.h, 1, 0)
        self.h.valueChanged.connect(self.scrolled_h)
        self.v.valueChanged.connect(self.scrolled_v)

    def scrolled_h(self, value):
        self.view.offset = value / 1000
        self.view.update()

    def scrolled_v(self, value):
        self.view.vscroll = value
        self.view.update()

    def update_scrollbars(self):
        view = self.view
        if not view.timeline:
            return
        seen = view.visible_seconds()
        total = max(view.doc.project.duration * 1.25 + 2, view.offset + seen)
        for bar, lo, page, value in (
                (self.h, int((total - seen) * 1000), int(seen * 1000), int(view.offset * 1000)),
                (self.v, max(0, view.content_height() - (view.height() - view.ruler)),
                 max(1, view.height() - view.ruler), view.vscroll)):
            bar.blockSignals(True)
            bar.setRange(0, max(0, lo))
            bar.setPageStep(max(1, page))
            bar.setValue(value)
            bar.blockSignals(False)
        view.vscroll = self.v.value()
