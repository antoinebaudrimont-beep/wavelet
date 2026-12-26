"""Exercise the installed player with muted, all-zero PCM over loopback."""
import collections
import contextlib
import sys
from pathlib import Path
import http.server
import json
import os
import struct
import subprocess
import tempfile
import threading
import time

requests = collections.Counter()


def chunk(tag, data):
    return tag + struct.pack("<I", len(data)) + data


fmt = struct.pack("<HHIIHH", 1, 1, 16000, 32000, 2, 16)
info = b"INFO" + chunk(b"INAM", b"Silent test\x00")
sample = chunk(b"RIFF", b"WAVE" + chunk(b"fmt ", fmt) + chunk(b"LIST", info)
               + chunk(b"data", bytes(32000 * 2)))


class Stream(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        requests[self.path] += 1
        if self.path not in ("/recover", "/switch", "/close"):
            self.send_error(503)
            return
        self.send_response(200)
        self.send_header("Content-Type", "audio/wav")
        self.send_header("Content-Length", str(len(sample)))
        self.end_headers()
        if self.path == "/recover" and requests[self.path] == 1:
            self.wfile.write(sample[:32000])
        else:
            self.wfile.write(sample)


@contextlib.contextmanager
def virtual_device():
    if "--disconnect" not in sys.argv:
        yield None
        return
    props = ("{ factory.name = support.null-audio-sink node.name = pocket_test_null "
             "media.class = Audio/Sink object.linger = false "
             "audio.position = [ FL FR ] priority.session = 1 }")
    with subprocess.Popen(["pw-cli", "-m", "create-node", "adapter", props],
                          stdout=subprocess.DEVNULL) as device:
        try:
            time.sleep(0.5)
            yield device
        finally:
            device.terminate()


os.environ.setdefault("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
with virtual_device() as device, tempfile.TemporaryDirectory() as config, http.server.ThreadingHTTPServer(("127.0.0.1", 0), Stream) as server:
    threading.Thread(target=server.serve_forever, daemon=True).start()
    env = dict(os.environ, XDG_CONFIG_HOME=config, XDG_STATE_HOME=config, QT_QUICK_CONTROLS_STYLE="Basic", QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
               QT_FORCE_STDERR_LOGGING="1", NO_PROXY="127.0.0.1")
    runtime = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
    env.update(XDG_RUNTIME_DIR=config, PIPEWIRE_RUNTIME_DIR=runtime,
               PULSE_SERVER=f"unix:{runtime}/pulse/native")
    url = f"http://127.0.0.1:{server.server_port}"
    fixture = dict(name="Été", url=url+"/new", favorite=True, country="France", rank=0)
    Path(config, "stations-import.json").write_text(json.dumps({"version": 1, "stations": [fixture]}))
    with subprocess.Popen(["python3", "-B", "tests/silent_session.py", url, *sys.argv[1:]], env=env) as app:
        try:
            deadline = time.monotonic() + 18
            peak = 0
            children = []
            confirmed = False
            while app.poll() is None and time.monotonic() < deadline:
                total = 0
                if not children or requests["/switch"] and not confirmed or not any(Path(f"/proc/{pid}").exists() for pid in children[2:]):
                    children = subprocess.run(["ps", "--ppid", str(app.pid), "-o", "pid="], text=True, capture_output=True).stdout.split()
                for pid in [app.pid, *children]:
                    try:
                        for line in Path(f"/proc/{pid}/status").read_text().splitlines():
                            if line.startswith("VmRSS:"):
                                total += int(line.split()[1])
                    except FileNotFoundError:
                        pass
                peak = max(peak, total)
                if requests["/switch"] and not confirmed:
                    graph = json.loads(subprocess.check_output(["pw-dump"]))
                    nodes = {x["id"]: x["info"]["props"] for x in graph
                             if x["type"] == "PipeWire:Interface:Node"}
                    links = [x["info"] for x in graph if x["type"] == "PipeWire:Interface:Link"
                             and x["info"]["state"] == "active"]
                    for link in links:
                        props = nodes[link["output-node-id"]]
                        if props.get("media.name") != "Qml Runtime":
                            continue
                        assert props["node.dont-fallback"] and props["node.dont-reconnect"]
                        assert props["node.dont-move"] and not props["node.follow-default-target"]
                        sink = nodes[link["input-node-id"]]
                        assert int(props["node.target"]) == link["input-node-id"]
                        if device:
                            assert sink["node.name"] == "pocket_test_null"
                        if not confirmed:
                            print("Guarded Qt output", sink["node.name"].split(".")[0])
                        confirmed = True
                    if confirmed and device:
                        device.terminate()
                    elif confirmed and sink.get("api.alsa.path") == "hw:i7,1":
                        status = Path("/proc/asound/card0/pcm1p/sub0/status")
                        print("Speaker PCM", status.read_text().splitlines()[0])
                if device and confirmed:
                    links = subprocess.check_output(["pw-link", "-l"], text=True)
                    assert not any("Qml Runtime" in block and "alsa_output." in block
                                   for block in links.replace("\n  ", " ").splitlines())
                time.sleep(0.1)
            print("Peak RSS (KiB)", peak, requests)
            assert app.poll() == 0 and confirmed
            if device:
                assert device.poll() is not None
                assert requests == {"/recover": 2, "/switch": 1}
            else:
                assert requests == {"/recover": 2, "/switch": 1, "/fail": 4, "/cancel": 2, "/close": 1}
        finally:
            if app.poll() is None:
                app.terminate()
