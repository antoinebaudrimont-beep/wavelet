"""Non-seekable synthetic MP3 with ICY metadata, gaps and 12 rapid switches."""
import http.server
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
import time

# Only zero-valued PCM, encoded locally. No sound device is used for generation.
frames = subprocess.check_output([
    "ffmpeg", "-v", "error", "-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo",
    "-t", "1.2", "-b:a", "128k", "-write_xing", "0", "-id3v2_version", "0", "-f", "mp3", "-"
])
tag = b"StreamTitle='Silent fixture';".ljust(32, b"\0")
soak = "--soak" in sys.argv
watchdog = "--watchdog" in sys.argv


class Live(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        self.send_response(200)
        self.send_header("Content-Type", "audio/mpeg")
        self.send_header("icy-br", "128")
        self.send_header("icy-metaint", "8192")
        self.end_headers()
        try:
            blocks = 180 if soak else 50
            content = frames * (blocks // 2)
            for i in range(blocks):
                if i == 9:
                    time.sleep(2.5)
                self.wfile.write(content[i*8192:(i+1)*8192] + b"\x02" + tag)
                time.sleep(0.51)
        except OSError:
            pass


with tempfile.TemporaryDirectory() as config, http.server.ThreadingHTTPServer(("127.0.0.1", 0), Live) as server:
    threading.Thread(target=server.serve_forever, daemon=True).start()
    runtime = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
    env = dict(os.environ, XDG_CONFIG_HOME=config, XDG_STATE_HOME=config, XDG_RUNTIME_DIR=config,
               PIPEWIRE_RUNTIME_DIR=runtime, PULSE_SERVER=f"unix:{runtime}/pulse/native",
               QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
               QT_QUICK_CONTROLS_STYLE="Basic", QT_FORCE_STDERR_LOGGING="1", NO_PROXY="127.0.0.1")
    url = f"http://127.0.0.1:{server.server_port}"
    with subprocess.Popen([sys.executable, "-B", "tests/silent_session.py", url, "--live", *sys.argv[1:]], env=env) as app:
        try:
            samples = []
            start = time.monotonic()
            while app.poll() is None and time.monotonic() - start < (90 if soak else 50 if watchdog else 25):
                table = subprocess.run(["ps", "-p", str(app.pid), "--ppid", str(app.pid),
                                        "-o", "comm=,rss="], text=True, capture_output=True).stdout
                assert table.count("curl") <= 1
                samples.append(sum(int(line.split()[-1]) for line in table.splitlines()))
                time.sleep(0.5 if soak else 0.25)
            print("Live switching RSS KiB peak", max(samples), "late", samples[-5:])
            print("Elapsed seconds", round(time.monotonic()-start, 1))
            assert app.poll() == 0
            log = (Path(config)/"pocket-dashboard/radio.log").read_text()
            assert "input-starved" in log and "http" not in log and "bluez" not in log
            if watchdog:
                assert log.count(" start") == 2 and time.monotonic() - start >= 25
            assert not (Path(config)/"pocket-dashboard-audio/player.ini").exists()
        finally:
            if app.poll() is None:
                app.terminate()
