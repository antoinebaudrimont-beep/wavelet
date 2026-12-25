"""Private, per-session control mailbox. Only typed radio requests are accepted."""
import configparser
import json
import os
import time
import subprocess
from urllib.parse import unquote

from gi.repository import GLib
from relay import Stream, LOG

EVENTS = {"startup", "buffer", "ipc", "stall", "eof", "network", "player", "route", "stop", "start"}


def verified_route(inputs, marker, sink_index):
    matches = [s for s in inputs if s["properties"].get("pocket.instance") == marker]
    if not matches:
        return None
    return all(s["sink"] == sink_index for s in matches)


class Control:
    def __init__(self, directory, atomic, run):
        self.command = directory / "play.ini"
        self.state = directory / "player.ini"
        self.atomic = atomic
        self.run = run
        self.last = self.node = ""
        self.stream = None
        self.timer = 0
        self.stop()

    def stop(self):
        if self.timer:
            GLib.source_remove(self.timer)
            self.timer = 0
        if self.stream:
            self.stream.close()
            self.stream = None
        self.verified = False
        self.check_at = 0

    def close(self):
        self.stop()
        self.command.unlink(missing_ok=True)
        self.state.unlink(missing_ok=True)

    def publish(self, **fields):
        data = dict(id=self.last, beat=time.monotonic_ns() // 1000000, **fields)
        self.atomic(self.state, "[General]\nsnapshot=" + json.dumps(json.dumps(data, ensure_ascii=False), ensure_ascii=False) + "\n")

    def read(self, session):
        parser = configparser.ConfigParser(interpolation=None)
        try:
            parser.read(self.command)
            encoded = parser.get("General", "request", fallback="")
            if not encoded:
                return
            action = json.loads(unquote(encoded))
            sequence = action["id"]
            if not isinstance(sequence, str) or not sequence.isdecimal() or sequence == self.last:
                return
            self.last = sequence
            self.stop()
            if action.get("event") in EVENTS:
                LOG.info("%s", action["event"])
            if not action.get("url"):
                return
            session.refresh()
            self.node = session.active_node
            if not self.node or session.blocked or self.node != action["node"]:
                self.publish(error="route")
                return
            self.stream = Stream(action["url"])
            self.session = session
            self.timer = GLib.timeout_add(500, self.tick)
            self.tick()
        except (OSError, ValueError, TypeError, KeyError, configparser.Error):
            self.publish(error="player")

    def lost(self):
        if self.stream:
            self.stop()
            LOG.info("route-lost")
            self.publish(error="route")

    def tick(self):
        stream = self.stream
        if not stream:
            return False
        now = time.monotonic()
        if stream.error:
            self.publish(error=stream.error)
            return True
        if stream.started and now >= self.check_at:
            try:
                inputs = json.loads(self.run("pactl", "-f", "json", "list", "sink-inputs"))
                index = next((r["index"] for r in self.session.rows if r["node"] == self.node), None)
                check = verified_route(inputs, str(os.getpid()), index)
            except (OSError, ValueError, KeyError, subprocess.SubprocessError):
                check = None
            if check is False or (self.verified and check is None):
                # The stream may have ended naturally. Only an actual route
                # change disarms recovery. Missing proof always closes the gate.
                self.verified = False
                if check is False:
                    self.lost()
                    return False
            self.verified = check is True
            self.check_at = now + (4 if self.verified else 0.5)
        # Keep a slow upstream open off the Qt thread until the prefill is
        # available. Subsequent refills use the same local HTTP connection.
        source = stream.url if stream.started or stream.queue.primed() else ""
        self.publish(source=source, size=stream.queue.size, filling=stream.queue.filling,
                     received=stream.ready.is_set(), verified=self.verified, title=stream.title)
        return True
