"""Starts LiveImageMaker behind a loading screen, so no console window is needed.

On the first start (or when requirements.txt changes) it also sets up .venv. Only the standard library
is used here, because nothing else is installed yet.

Put your own square picture in splash.png next to this file (480x480 or 960x960 look best).
"""
import os
import queue
import re
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
SIZE = 480                       # side of the loading screen at 100 % screen scaling
WINDOWS = sys.platform.startswith("win")
NO_WINDOW = getattr(subprocess, "CREATE_NO_WINDOW", 0)

# rough download sizes in MB, only used to move the bar at a sensible pace
EXPECTED_MB = {"pyside6": 210, "opencv-python-headless": 45, "numpy": 15, "imageio-ffmpeg": 30, "moderngl": 2}


class SetupError(Exception):
    pass


def requirement_name(line):
    return re.split(r"[<>=!~\[; ]", line, maxsplit=1)[0]


class Starter:
    """Everything that happens behind the loading screen. Reports through `tell(kind, fraction, text)`
    with kind "progress", "done" or "error"."""

    def __init__(self, tell, root=HERE, args=()):
        self.tell = tell
        self.root = Path(root)
        self.args = list(args)
        self.venv = self.root / ".venv"
        self.marker = self.venv / "installed.txt"
        self.log_path = self.root / "userdata" / "setup.log"
        self.process = None
        self.cancelled = False
        self.fraction = 0.0

    # ---- places ----

    def venv_python(self, windowless=False):
        if WINDOWS:
            return self.venv / "Scripts" / ("pythonw.exe" if windowless else "python.exe")
        return self.venv / "bin" / "python"

    def requirements(self):
        lines = (self.root / "requirements.txt").read_text(encoding="utf-8").splitlines()
        return [line.split("#")[0].strip() for line in lines if line.split("#")[0].strip()]

    def venv_works(self):
        if not self.venv_python().exists():
            return False
        try:
            return subprocess.run([str(self.venv_python()), "-c", "import sys"], creationflags=NO_WINDOW,
                                  stdin=subprocess.DEVNULL, capture_output=True, timeout=60).returncode == 0
        except (OSError, subprocess.SubprocessError):
            return False

    def installed(self):
        try:
            return self.marker.read_text(encoding="utf-8").split() == self.requirements()
        except OSError:
            return False

    # ---- steps ----

    def progress(self, fraction, text):
        self.fraction = max(self.fraction, min(1.0, fraction))
        self.tell("progress", self.fraction, text)

    def run(self):
        try:
            working = self.venv_works()
            set_up = not (working and self.installed())
            if set_up:
                self.set_up(working)
            if not self.cancelled:
                self.start_app(0.85 if set_up else 0.0, set_up)
        except SetupError as e:
            if not self.cancelled:
                self.tell("error", self.fraction, str(e))
        except Exception as e:                    # anything unexpected must still be shown
            self.tell("error", self.fraction, f"{type(e).__name__}: {e}")

    def command(self, command, on_line, log):
        """Runs a setup command without a window, passing its output on line by line."""
        log.write("> " + " ".join(command) + "\n")
        self.process = subprocess.Popen(
            command, cwd=self.root, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT, encoding="utf-8", errors="replace", creationflags=NO_WINDOW,
            env={**os.environ, "PYTHONIOENCODING": "utf-8"})
        last = []
        for line in self.process.stdout:
            line = line.rstrip()
            if not line.startswith("Progress "):
                log.write(line + "\n")
                log.flush()
                last = (last + [line])[-4:]
            on_line(line)
        code = self.process.wait()
        self.process = None
        if code and not self.cancelled:
            raise SetupError("\n".join(last) or f"The command failed with code {code}.")

    def set_up(self, working):
        if sys.version_info < (3, 10) or sys.maxsize <= 2 ** 32:
            raise SetupError("LiveImageMaker needs 64-bit Python 3.10 or newer.\n"
                             f"This is Python {sys.version.split()[0]}.")
        self.log_path.parent.mkdir(exist_ok=True)
        with open(self.log_path, "w", encoding="utf-8") as log:
            if not working:
                self.progress(0.01, "Creating the Python environment (only the first time)")
                python = Path(sys.executable)
                if python.name.lower() == "pythonw.exe":
                    python = python.with_name("python.exe")
                clear = ["--clear"] if self.venv.exists() else []
                self.command([str(python), "-m", "venv", *clear, str(self.venv)], lambda line: None, log)
            self.marker.unlink(missing_ok=True)
            raw = ["--progress-bar", "raw"] if self.pip_version() >= (24, 1) else []
            requirements = self.requirements()
            weights = [EXPECTED_MB.get(requirement_name(r).lower(), 10) + 20 for r in requirements]
            start = 0.08
            for number, (requirement, weight) in enumerate(zip(requirements, weights), 1):
                if self.cancelled:
                    return
                end = start + (0.85 - 0.08) * weight / sum(weights)
                title = f"Installing {requirement_name(requirement)} ({number} of {len(requirements)})"
                self.progress(start, title)
                self.command([str(self.venv_python()), "-m", "pip", "install", "--disable-pip-version-check",
                              *raw, requirement], self.pip_reader(title, requirement, start, end), log)
                start = end
            if not self.cancelled:
                self.marker.write_text("\n".join(requirements), encoding="utf-8")

    def pip_version(self):
        try:
            out = subprocess.run([str(self.venv_python()), "-m", "pip", "--version"], creationflags=NO_WINDOW,
                                 stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=120).stdout
            found = re.match(r"pip (\d+)\.(\d+)", out)
            return (int(found[1]), int(found[2])) if found else (0, 0)
        except (OSError, subprocess.SubprocessError):
            return (0, 0)

    def pip_reader(self, title, requirement, start, end):
        expected = EXPECTED_MB.get(requirement_name(requirement).lower(), 10) * 1e6
        state = {"finished": 0, "current": 0}

        def read(line):
            found = re.match(r"Progress (\d+) of (\d+)", line)
            if found:
                got, total = int(found[1]), int(found[2])
                if got < state["current"]:        # the next file has begun
                    state["finished"] += state["current"]
                state["current"] = got
                part = min(0.95, (state["finished"] + got) / expected)
                self.progress(start + (end - start) * part,
                              f"{title}\ndownloading {got / 1e6:.0f} of {total / 1e6:.0f} MB")
                return
            word = line.strip()
            if word.startswith(("Collecting", "Downloading", "Installing collected")):
                if word.startswith("Installing collected"):
                    word = "unpacking, this can take a moment"
                self.progress(self.fraction + (end - self.fraction) * 0.05, f"{title}\n{word[:70]}")

        return read

    def start_app(self, base, set_up):
        self.progress(base + 0.02, "Starting")
        with tempfile.TemporaryDirectory(prefix="lim_") as folder:
            report = Path(folder) / "progress.txt"
            python = self.venv_python(windowless=True)
            self.process = subprocess.Popen(
                [str(python), str(self.root / "main.py"), *self.args],
                env={**os.environ, "LIM_SPLASH": str(report)})
            if WINDOWS:
                import ctypes
                ctypes.windll.user32.AllowSetForegroundWindow(self.process.pid)
            while not self.cancelled:
                code = self.process.poll()        # asked first, so a last report is not missed
                try:
                    fraction, _, text = report.read_text(encoding="utf-8").partition("\t")
                    fraction = float(fraction)
                except (OSError, ValueError):
                    fraction, text = None, ""
                if text == "done":
                    break
                if code is not None:
                    if code:
                        self.marker.unlink(missing_ok=True)   # check the packages again next time
                        raise SetupError(f"The app closed while starting (code {code}).\n"
                                         "Details are in userdata/log.txt. Starting once more will also "
                                         "check the installed packages.")
                    break
                if fraction is not None:
                    self.progress(base + (1 - base) * fraction, text)
                time.sleep(0.03)
            self.process = None
        if not self.cancelled:
            self.tell("done", 1.0, "")

    def cancel(self):
        self.cancelled = True
        process = self.process
        if process is not None and process.poll() is None:
            process.terminate()


# ---- the window ----

def picture_factors(width, target):
    """Whole-number enlarge / shrink pair (all Tk can do) that brings `width` closest to `target`."""
    pairs = ((z, s) for s in range(1, 9) for z in range(1, 5))
    return min(pairs, key=lambda p: (abs(width * p[0] / p[1] - target), p[0] + p[1]))


class Window:
    def __init__(self, tk, args):
        self.tk = tk
        if WINDOWS:
            import ctypes
            try:
                ctypes.windll.shcore.SetProcessDpiAwareness(1)     # sharp on scaled screens
            except (OSError, AttributeError):
                pass
        self.root = root = tk.Tk()
        root.withdraw()
        root.title("LiveImageMaker")
        self.scale = max(1.0, root.winfo_fpixels("1i") / 96.0)
        side = round(SIZE * self.scale)
        picture = self.load_picture(side)
        width, height = (picture.width(), picture.height()) if picture else (side, side)
        root.overrideredirect(True)
        x = (root.winfo_screenwidth() - width) // 2
        y = (root.winfo_screenheight() - height) // 2
        root.geometry(f"{width}x{height}+{x}+{y}")
        self.canvas = canvas = tk.Canvas(root, width=width, height=height, highlightthickness=0, bd=0,
                                         bg="#2b2440")
        canvas.pack()
        if picture:
            self.picture = picture                # Tk forgets pictures nobody holds
            canvas.create_image(0, 0, anchor="nw", image=picture)
        else:
            self.draw_fallback(width, height)

        unit = width / 480
        self.box = (28 * unit, height - 40 * unit, width - 28 * unit, height - 28 * unit)
        canvas.create_rectangle(16 * unit, height - 104 * unit, width - 16 * unit, height - 14 * unit,
                                fill="#1b1629", outline="#6b5a99")
        canvas.create_rectangle(*self.box, fill="#3a3155", outline="")
        self.bar = canvas.create_rectangle(self.box[0], self.box[1], self.box[0], self.box[3],
                                           fill="#c3a6ff", outline="")
        self.text = canvas.create_text(self.box[0], height - 92 * unit, anchor="nw", fill="#f1ecff",
                                       width=self.box[2] - self.box[0], text="Starting",
                                       font=("Segoe UI", -max(11, round(14 * unit))))
        self.close = canvas.create_text(width - 14 * unit, 12 * unit, text="✕", fill="#d9d0f2",
                                        font=("Segoe UI", -max(12, round(17 * unit))))
        canvas.tag_bind(self.close, "<Button-1>", lambda e: self.quit())
        root.bind("<Escape>", lambda e: self.quit())
        canvas.bind("<ButtonPress-1>", self.grab)
        canvas.bind("<B1-Motion>", self.drag)

        self.messages = queue.Queue()
        self.starter = Starter(lambda *m: self.messages.put(m), args=args)
        self.failed = False
        root.deiconify()
        if WINDOWS:
            self.show_in_taskbar()
        root.lift()
        root.attributes("-topmost", True)
        root.after(800, lambda: root.attributes("-topmost", False))
        root.focus_force()
        threading.Thread(target=self.starter.run, daemon=True).start()
        root.after(30, self.poll)

    def load_picture(self, side):
        path = HERE / "splash.png"
        if not path.exists():
            return None
        try:
            picture = self.tk.PhotoImage(file=str(path))
            enlarge, shrink = picture_factors(picture.width(), side)
            if enlarge > 1:
                picture = picture.zoom(enlarge)
            if shrink > 1:
                picture = picture.subsample(shrink)
            return picture
        except self.tk.TclError:                  # not a picture Tk can read: use the fallback
            return None

    def draw_fallback(self, w, h):
        c = self.canvas
        c.create_oval(w * 0.60, h * 0.20, w * 0.76, h * 0.36, fill="#ffd9a8", outline="")
        c.create_polygon(0, h * 0.68, w * 0.30, h * 0.40, w * 0.62, h * 0.72, w * 0.62, h, 0, h,
                         fill="#4a3d6e", outline="")
        c.create_polygon(w * 0.25, h, w * 0.68, h * 0.48, w, h * 0.70, w, h, fill="#5d4b8a", outline="")
        c.create_text(w / 2, h * 0.11, text="LiveImageMaker", fill="#f1ecff",
                      font=("Segoe UI", -round(w * 0.075), "bold"))

    def show_in_taskbar(self):
        """A window without a frame has no taskbar button, and could get lost behind others."""
        import ctypes
        self.root.update_idletasks()
        user32 = ctypes.windll.user32
        handle = user32.GetParent(self.root.winfo_id())
        style = user32.GetWindowLongW(handle, -20)
        user32.SetWindowLongW(handle, -20, (style & ~0x80) | 0x40000)
        self.root.withdraw()
        self.root.deiconify()

    def grab(self, event):
        self.offset = (event.x, event.y)

    def drag(self, event):
        x, y = getattr(self, "offset", (event.x, event.y))
        self.root.geometry(f"+{event.x_root - x}+{event.y_root - y}")

    def set_bar(self, fraction):
        x0, y0, x1, y1 = self.box
        self.canvas.coords(self.bar, x0, y0, x0 + (x1 - x0) * fraction, y1)

    def poll(self):
        try:
            while True:
                kind, fraction, text = self.messages.get_nowait()
                if kind == "done":
                    self.root.destroy()
                    return
                self.set_bar(fraction)
                if kind == "error":
                    self.show_error(text)
                    return
                self.canvas.itemconfigure(self.text, text=text)
        except queue.Empty:
            pass
        self.root.after(30, self.poll)

    def show_error(self, text):
        self.failed = True
        c = self.canvas
        w, h = int(c["width"]), int(c["height"])
        unit = w / 480
        c.itemconfigure(self.bar, fill="#ff8a8a")
        c.create_rectangle(16 * unit, 30 * unit, w - 16 * unit, h - 120 * unit, fill="#1b1629",
                           outline="#ff8a8a")
        c.create_text(30 * unit, 44 * unit, anchor="nw", width=w - 60 * unit, fill="#f1ecff",
                      text="LiveImageMaker could not start\n\n" + text[-600:],
                      font=("Segoe UI", -max(11, round(13 * unit))))
        c.itemconfigure(self.text, text="Press Esc or ✕ to close. The full messages are in the userdata "
                                        "folder.")

    def quit(self):
        self.starter.cancel()
        self.root.destroy()


def run_in_console(args):
    """For a Python installed without Tcl/Tk: the same steps, written out as text."""
    failed = []
    last = [""]

    def tell(kind, fraction, text):
        if kind == "error":
            failed.append(text)
            print("\n" + text)
        elif text and text.split("\n")[0] != last[0]:
            last[0] = text.split("\n")[0]
            print(f"{fraction * 100:3.0f} %  {last[0]}")

    Starter(tell, args=args).run()
    if failed:
        input("\nPress Enter to close.")
    return 1 if failed else 0


def main(argv):
    args = [a for a in argv if a != "--console"]
    if "--console" not in argv:
        try:
            import tkinter
            window = Window(tkinter, args)
        except Exception:                         # no Tk, or it cannot open a window
            python = Path(sys.executable)
            if WINDOWS and python.name.lower() == "pythonw.exe":
                subprocess.Popen([str(python.with_name("python.exe")), str(Path(__file__).resolve()),
                                  "--console", *args], creationflags=subprocess.CREATE_NEW_CONSOLE)
                return 0
        else:
            window.root.mainloop()
            return 1 if window.failed else 0
    return run_in_console(args)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
