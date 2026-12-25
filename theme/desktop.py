"""Mirror only the active desktop image URI and palette in the session directory."""
import json
from pathlib import Path
import re
import tomllib
import subprocess

from gi.repository import Gio, GLib


def desktop_state(root):
    data = {}
    try:
        path = (root / "background").resolve(strict=True)
        if path.is_file() and path.suffix.lower() in (".webp", ".png", ".jpg", ".jpeg"):
            data.update(image=path.as_uri(), version=str(path.stat().st_mtime_ns))
    except (OSError, RuntimeError):
        pass
    try:
        colors = tomllib.loads((root / "theme/colors.toml").read_text())
        for key in ("accent", "magenta", "orange", "background"):
            if re.fullmatch("#[0-9a-fA-F]{6}", str(colors.get(key))):
                data[key] = colors[key]
    except (OSError, ValueError):
        pass
    return data


class Desktop:
    def __init__(self, path, atomic):
        self.root = Path.home() / ".local/state/omarchy/current"
        self.path = path
        self.atomic = atomic
        self.thumbnail = path.with_name("wallpaper.jpg")
        self.current = None
        self.watches = []
        self.pending = False
        self.refresh()

    def changed(self, *_):
        if not self.pending:
            self.pending = True
            GLib.timeout_add(300, self.refresh)

    def refresh(self):
        self.pending = False
        for watch in self.watches:
            watch.cancel()
        self.watches.clear()
        if self.root.is_dir():
            for path in (self.root, self.root / "theme", self.root / "background"):
                try:
                    watch = Gio.File.new_for_path(str(path)).monitor(0, None)
                    watch.connect("changed", self.changed)
                    self.watches.append(watch)
                except GLib.Error:
                    pass
        state = desktop_state(self.root)
        fingerprint = (state.get("image"), state.get("version"))
        if fingerprint != self.current:
            self.thumbnail.unlink(missing_ok=True)
            self.current = fingerprint
            if state.get("image"):
                # The stock 6930px WebP otherwise transiently allocates ~105 MiB
                # in Qt. Use the already installed shrink-on-load decoder once.
                try:
                    subprocess.run(["vipsthumbnail", "--vips-concurrency=1", "-s", "1240x1240",
                                    f"--path={self.thumbnail}[Q=92,strip]", str(self.root/"background")],
                                   check=True, stderr=subprocess.DEVNULL, timeout=2)
                except (OSError, subprocess.SubprocessError):
                    self.thumbnail.unlink(missing_ok=True)
        if self.thumbnail.is_file():
            state["image"] = self.thumbnail.as_uri()
            state["version"] = str(self.thumbnail.stat().st_mtime_ns)
        payload = json.dumps(state)
        self.atomic(self.path, "[General]\ntheme=" + json.dumps(payload) + "\n")
        return False
