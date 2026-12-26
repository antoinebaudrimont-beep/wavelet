"""Session-local PipeWire guard, output status and paired-speaker control."""
import configparser
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import time

from gi.repository import Gio, GLib, GLibUnix
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from theme.desktop import Desktop
from control import Control
from relay import configure_log, LOG
from radio import exchange
from outputs import A2DP, ADAPTER, DEVICE, Reconnect, output_list, speakers

RUNTIME = Path(os.environ["XDG_RUNTIME_DIR"]) / "pocket-dashboard-audio"
PREF = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "pocket-dashboard-output.json"
REQUEST = RUNTIME / "request.ini"
STATE = RUNTIME / "outputs.ini"
TRANSFER = RUNTIME / "transfer.ini"
RESULT = RUNTIME / "result.ini"


def run(*args):
    return subprocess.check_output(args, text=True, timeout=3, stderr=subprocess.DEVNULL).strip()


def atomic(path, text):
    temp = path.with_suffix(".tmp")
    temp.write_text(text, encoding="utf-8")
    temp.replace(path)


def guard(directory):
    # Preserve the resolved client defaults and drop-ins. Only this process
    # tree sees the additional policy. No changes to the user's global graph.
    files = list(json.loads(run("pw-config", "-n", "client.conf", "paths")).values())
    (directory / "client.conf").symlink_to(files[0])
    overrides = directory / "client.conf.d"
    overrides.mkdir()
    for i, path in enumerate(files[1:]):
        (overrides / f"{i:04d}.conf").symlink_to(path)
    (overrides / "zz-radio.conf").write_text("""stream.properties = {
        pocket.instance = "marker"
        node.dont-fallback = true
        node.dont-reconnect = true
        node.dont-move = true
        node.follow-default-target = false
    }
""".replace("marker", str(os.getpid())))
    return dict(os.environ, PIPEWIRE_CONFIG_DIR=str(directory), QT_AUDIO_BACKEND="pipewire")


class Session:
    def __init__(self):
        self.bus = None
        self.pending = None
        self.retry = Reconnect()
        self.availability = (False, False)
        self.error = ""
        self.last = ""
        self.losses = 0
        self.active_node = ""
        self.timer = 0
        self.retry_timer = 0
        self.key = ""
        self.blocked = False
        if PREF.exists():
            try:
                data = json.loads(PREF.read_text())
                if not isinstance(data["key"], str) or not data["key"] or not isinstance(data["blocked"], bool):
                    raise ValueError("Invalid output preference")
                self.key = data["key"]
                self.blocked = data["blocked"]
            except (ValueError, KeyError, TypeError):
                self.key = "invalid"
        try:
            self.fault = "Bottom Amp event failed" in run(
                "journalctl", "-k", "-b", "-n", "1", "--no-pager", "-g", "Bottom Amp event failed")
        except (OSError, subprocess.SubprocessError):
            self.fault = False
        try:
            self.bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
            self.bus.signal_subscribe("org.bluez", "org.freedesktop.DBus.Properties",
                                      "PropertiesChanged", None, None, 0, self.properties_changed)
            self.bus.signal_subscribe("org.bluez", "org.freedesktop.DBus.ObjectManager",
                                      None, None, None, 0, lambda *_: self.schedule())
        except GLib.Error:
            pass
        self.logos = exchange.logos(PREF.parent)
        self.control = Control(RUNTIME, atomic, run)
        self.monitor = Gio.File.new_for_path(str(RUNTIME)).monitor_directory(0, None)
        self.monitor.connect("changed", self.changed)
        self.last_request = ""
        self.rows = []
        self.devices = {}
        self.refresh()

    def properties_changed(self, bus, sender, path, interface, signal_name, params):
        target, changes, invalid = params.unpack()
        if (target == DEVICE and changes.get("Connected") is False and
                self.key in self.devices and self.devices[self.key][0] == path):
            self.invalidate()
        relevant = {"Paired", "Powered", "Connected", "UUIDs", "Alias", "ServicesResolved"}
        if target in (DEVICE, ADAPTER) and relevant.intersection([*changes, *invalid]):
            self.schedule()

    def invalidate(self):
        if self.active_node:
            self.losses += 1
            self.active_node = ""
            self.control.lost()

    def changed(self, monitor, file, other, event):
        if file.get_path() == str(TRANSFER) and event in (
                Gio.FileMonitorEvent.CHANGES_DONE_HINT, Gio.FileMonitorEvent.CREATED, Gio.FileMonitorEvent.MOVED_IN):
            exchange.respond(PREF.parent, TRANSFER, atomic)
        if any(f and f.get_path() == str(self.control.command) for f in (file, other)):
            self.control.read(self)
        if any(f and f.get_path() == str(REQUEST) for f in (file, other)):
            self.schedule()

    def schedule(self):
        if not self.timer:
            self.timer = GLib.timeout_add(100, self.refresh)

    def remember(self):
        PREF.parent.mkdir(parents=True, exist_ok=True)
        atomic(PREF, json.dumps(dict(key=self.key, blocked=self.blocked)))

    def command(self):
        parser = configparser.ConfigParser(interpolation=None)
        try:
            parser.read(REQUEST)
            request = parser.get("General", "request", fallback="")
            if not request or request == self.last_request:
                return
            self.last_request = request
            _, action, key = request.split("|", 2)
        except (configparser.Error, ValueError):
            return
        if action == "refresh":
            # The request triggered this fresh BlueZ and pactl snapshot.
            return
        if self.pending or key not in [row["key"] for row in self.rows]:
            return
        if action not in ("select", "connect", "disconnect"):
            return
        if action != "select" and key not in self.devices:
            return
        self.error = ""
        if action != "disconnect" or self.key == key:
            self.key = key
            self.blocked = action == "disconnect"
            self.retry.reset()
            self.remember()
        if action == "disconnect":
            self.profile(key, False)

    def profile(self, key, connect):
        path = self.devices[key][0]
        self.pending = key
        self.error = ""

        def done(bus, result):
            try:
                bus.call_finish(result)
            except GLib.Error as exc:
                if "AlreadyConnected" not in str(exc):
                    LOG.warning("a2dp-connect-failed" if connect else "a2dp-disconnect-failed")
                    self.error = "Connection failed" if connect else "Disconnect failed"
            if connect and not self.error and self.key == key:
                self.retry.profile_connected(time.monotonic())
            self.pending = None
            self.schedule()

        self.bus.call("org.bluez", path, DEVICE, "ConnectProfile" if connect else "DisconnectProfile",
                      GLib.Variant("(s)", (A2DP,)), None, 0, 12000, None, done)

    def refresh(self):
        if self.timer:
            GLib.source_remove(self.timer)
            self.timer = 0
        objects = {}
        if self.bus:
            try:
                objects = self.bus.call_sync("org.bluez", "/", "org.freedesktop.DBus.ObjectManager",
                    "GetManagedObjects", None, None, 0, 2000, None).unpack()[0]
            except GLib.Error:
                pass
        self.devices = speakers(objects)
        powered = any(i.get(ADAPTER, {}).get("Powered") for i in objects.values())
        try:
            sinks = json.loads(run("pactl", "-f", "json", "list", "sinks"))
            cards = json.loads(run("pactl", "-f", "json", "list", "cards")) if self.devices else []
            self.rows = output_list(objects, sinks, cards, self.fault)
            if not self.key:
                default = run("pactl", "get-default-sink")
                self.key = next((r["key"] for r in self.rows if r["node"] == default), "")
                if self.key in self.devices:
                    self.remember()
        except (OSError, ValueError, subprocess.SubprocessError):
            self.rows = []
        self.command()
        selected = next((r for r in self.rows if r["key"] == self.key), {})
        node = selected.get("node", "")
        if self.active_node != node:
            self.invalidate()
        self.active_node = node
        available = powered and self.key in self.devices
        now = time.monotonic()
        state = (available, bool(selected.get("connected")))
        if any(new and not old for old, new in zip(self.availability, state)):
            self.retry.rediscovered(now)
        self.availability = state
        if not self.pending and self.retry.request(now, available, bool(node), self.blocked):
            self.profile(self.key, True)
        waiting = available and not self.blocked and now < self.retry.wait_until and not node
        if node and not self.pending and not self.blocked:
            self.error = ""
        if self.retry_timer:
            GLib.source_remove(self.retry_timer)
            self.retry_timer = 0
        if not self.pending and available and not self.blocked and not node:
            delay = max(0.1, (self.retry.wait_until if waiting else self.retry.due) - now)
            def wake():
                self.retry_timer = 0
                self.schedule()
            self.retry_timer = GLib.timeout_add(int(delay * 1000), wake)
        if not self.pending and not waiting and not node and available and not self.blocked and self.retry.attempts >= len(self.retry.delays):
            self.error = "Speaker unavailable. Check its power or tap Connect."
        status = dict(logos=self.logos, fault=self.fault, rows=self.rows, selected=self.key, powered=powered, waiting=waiting,
                      busy=self.pending or "", error=self.error, losses=self.losses,
                      blocked=self.blocked, request=self.last_request)
        payload = json.dumps(status, ensure_ascii=False)
        if payload != self.last:
            atomic(STATE, "[General]\nsnapshot=" + json.dumps(payload, ensure_ascii=False) + "\n")
            self.last = payload
        return False


class Subscription:
    """One subscriber at a time, with a delayed restart after exit."""
    def __init__(self, refresh):
        self.refresh = refresh
        self.proc = None
        self.watch = self.child = self.restart = 0
        self.delay = 2

    def start(self):
        if self.proc or self.restart:
            return
        try:
            self.proc = subprocess.Popen(["pactl", "subscribe"], stdout=subprocess.PIPE,
                                         env=dict(os.environ, LC_ALL="C"))
        except OSError:
            self.retry()
            return
        self.watch = GLib.io_add_watch(self.proc.stdout.fileno(), GLib.IO_IN | GLib.IO_HUP, self.event)
        self.child = GLib.child_watch_add(self.proc.pid, self.exited)
        if self.delay > 2:
            self.refresh()

    def event(self, fd, condition):
        line = os.read(fd, 8192)
        if not line:
            self.watch = 0
            return False
        self.delay = 2
        if any(k in line for k in (b" on sink #", b" on card #", b" on server ")):
            self.refresh()
        return True

    def exited(self, pid, status):
        self.proc.returncode = os.waitstatus_to_exitcode(status)
        self.proc.stdout.close()
        self.proc = None
        self.child = 0
        if self.watch:
            GLib.source_remove(self.watch)
            self.watch = 0
        self.retry()

    def retry(self):
        def resume():
            self.restart = 0
            self.start()
        self.restart = GLib.timeout_add_seconds(self.delay, resume)
        self.delay = min(60, self.delay * 2)
        self.refresh()

    def close(self):
        for source in (self.watch, self.child, self.restart):
            if source:
                GLib.source_remove(source)
        if self.proc:
            self.proc.terminate()
            self.proc.wait()
            self.proc.stdout.close()


def main(qml=("./Main.qml",)):
    RUNTIME.mkdir(mode=0o700, exist_ok=True)
    for path in (REQUEST, STATE, TRANSFER, RESULT, RUNTIME / "play.ini", RUNTIME / "player.ini"):
        path.unlink(missing_ok=True)
    loop = GLib.MainLoop()
    with tempfile.TemporaryDirectory(dir=RUNTIME) as tmp:
        env = guard(Path(tmp))
        configure_log(Path(os.getenv("XDG_STATE_HOME") or Path.home()/".local/state") / "pocket-dashboard")
        session = Session()
        desktop = Desktop(RUNTIME / "desktop.ini", atomic)
        events = Subscription(session.schedule)
        events.start()
        app = subprocess.Popen(["qml6", *qml], env=env, stderr=subprocess.DEVNULL if qml == ("./Main.qml",) else None)
        def exited(pid, status):
            app.returncode = os.waitstatus_to_exitcode(status)
            loop.quit()

        GLib.child_watch_add(app.pid, exited)
        for sig in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
            GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, sig, loop.quit)
        try:
            loop.run()
        finally:
            session.control.close()
            events.close()
            if app.poll() is None:
                app.terminate()
                app.wait()
            for path in (REQUEST, STATE, TRANSFER, RESULT, desktop.path, desktop.thumbnail):
                path.unlink(missing_ok=True)

        if app.returncode:
            sys.exit(1 if app.returncode < 0 else app.returncode)

if __name__ == "__main__":
    main()
