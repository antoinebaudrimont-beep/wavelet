"""One bounded compressed-audio queue between an HTTP source and Qt FFmpeg."""
from collections import deque
from http.server import BaseHTTPRequestHandler, HTTPServer
from logging.handlers import RotatingFileHandler
import logging
import re
import secrets
import socket
import subprocess
import threading
from urllib.parse import urlsplit

LIMIT = 16 * 1024 * 1024
READ_AHEAD = 10
TIMEOUT = 15
LOG = logging.getLogger("radio.events")
LOG.propagate = False


def configure_log(folder):
    folder.mkdir(mode=0o700, parents=True, exist_ok=True)
    handler = RotatingFileHandler(folder / "radio.log", maxBytes=65536, backupCount=1, delay=True)
    handler.setFormatter(logging.Formatter("%(asctime)s %(message)s"))
    LOG.addHandler(handler)
    LOG.setLevel(logging.INFO)


def valid_url(url):
    try:
        parts = urlsplit(url)
        return (len(url) <= 2048 and parts.scheme in ("http", "https") and
                bool(parts.hostname) and parts.username is None and parts.port != 0 and
                not re.search(r'[\x00-\x20"\\]', url))
    except ValueError:
        return False


class Reservoir:
    """Single producer/consumer. Block at the high water mark, never drop packets."""
    def __init__(self):
        self.cv = threading.Condition()
        self.blocks = deque()
        self.size = 0
        self.closed = self.eof = False
        self.filling = True
        self.configure(128)

    def configure(self, kbps):
        self.rate = min(max(kbps, 16), 2048) * 125
        self.capacity = min(LIMIT, READ_AHEAD * self.rate)
        self.threshold = self.rate * 4

    def put(self, data):
        with self.cv:
            self.cv.wait_for(lambda: self.closed or self.size + len(data) <= self.capacity)
            if self.closed:
                return False
            # Coalesce tiny network reads to bound per-packet overhead.
            if self.blocks and len(self.blocks[-1]) + len(data) <= 4096:
                self.blocks[-1].extend(data)
            else:
                self.blocks.append(bytearray(data))
            self.size += len(data)
            self.cv.notify_all()
            return True

    def primed(self):
        with self.cv:
            return self.size >= self.threshold or self.eof

    def finish(self, cancel=False):
        with self.cv:
            self.eof = True
            self.closed |= cancel
            self.cv.notify_all()

    def take(self):
        with self.cv:
            if not self.filling and not self.cv.wait_for(lambda: self.size or self.eof, 0.75):
                self.filling = True
                self.threshold = self.rate * 2
                LOG.info("input-starved")
            if self.filling:
                self.cv.wait_for(lambda: self.size >= self.threshold or self.eof)
                self.filling = False
            if not self.blocks or self.closed:
                return None
            block = self.blocks.popleft()
            self.size -= len(block)
            self.cv.notify_all()
            return block


class Unavailable(ValueError):
    """The source explicitly refused access or returned a non-audio resource."""


def headers(pipe):
    # curl includes the headers of each redirect. Never pass them to the decoder.
    for _ in range(7):
        line = pipe.readline(4096)
        if not line.startswith(b"HTTP/"):
            raise ValueError
        status = int(line.split()[1])
        fields = {}
        for _ in range(128):
            line = pipe.readline(8192)
            if line in (b"\r\n", b"\n"):
                break
            key, _, value = line.partition(b":")
            fields[key.lower()] = value.strip()
        else:
            raise ValueError
        if status == 200:
            return fields
        if status in (401, 403, 404, 410, 451):
            raise Unavailable
        if not 300 <= status < 400:
            raise ValueError
    raise ValueError


class Stream:
    def __init__(self, address):
        if not valid_url(address):
            raise ValueError("Invalid address")
        self.queue = Reservoir()
        self.title = ""
        self.kind = "audio/mpeg"
        self.length = None
        self.ready = threading.Event()
        self.client = None
        self.error = ""
        self.started = False
        self.path = "/" + secrets.token_hex(24)
        self.server = HTTPServer(("127.0.0.1", 0), Handler)
        self.server.owner = self
        self.url = f"http://127.0.0.1:{self.server.server_port}{self.path}"
        # Feed the URL via stdin. Never expose it in argv or diagnostics.
        try:
            self.fetch = subprocess.Popen([
                "curl", "-q", "--globoff", "--silent", "--location", "--max-redirs", "6",
                "--proto", "=http,https", "--connect-timeout", str(TIMEOUT),
                "--speed-time", str(TIMEOUT), "--speed-limit", "1", "--no-buffer",
                "--include", "--suppress-connect-headers", "-H", "Icy-MetaData: 1",
                "--config", "-"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL)
            self.fetch.stdin.write(('url = "' + address + '"\n').encode())
            self.fetch.stdin.close()
        except OSError:
            self.server.server_close()
            raise
        self.reader = threading.Thread(target=self.read, daemon=True)
        self.writer = threading.Thread(target=self.server.serve_forever, args=(0.05,), daemon=True)
        self.reader.start()
        self.writer.start()

    def read(self):
        try:
            with self.fetch.stdout as pipe:
                fields = headers(pipe)
                kind = fields.get(b"content-type", b"audio/mpeg").split(b";")[0]
                if not re.fullmatch(rb"audio/[a-zA-Z0-9.+-]+|application/(ogg|octet-stream)", kind):
                    raise Unavailable
                self.kind = kind.decode()
                rate = fields.get(b"icy-br", b"")
                self.queue.configure(int(rate) if rate.isdigit() else 128)
                interval = int(fields.get(b"icy-metaint", 0))
                if not interval and fields.get(b"content-length", b"").isdigit():
                    self.length = int(fields[b"content-length"])
                if interval < 0:
                    raise ValueError
                self.ready.set()
                remaining = interval
                while not self.queue.closed:
                    block = pipe.read1(min(4096, remaining or 4096))
                    if not block or not self.queue.put(block):
                        break
                    if interval:
                        remaining -= len(block)
                        if not remaining:
                            length = pipe.read(1)
                            if not length:
                                break
                            tag = pipe.read(length[0] * 16)
                            match = re.search(rb"StreamTitle='(.*?)';", tag)
                            if match:
                                self.title = match[1].decode("utf-8", "replace")[:200]
                            remaining = interval
                result = self.fetch.wait()
                if result and not self.queue.closed:
                    LOG.info("transfer-failed %d", result)
                    self.error = "network"
        except Unavailable:
            self.error = "unavailable"
        except (OSError, ValueError, IndexError):
            self.error = "network"
        finally:
            self.ready.set()
            self.queue.finish()

    def close(self):
        self.queue.finish(cancel=True)
        self.ready.set()
        if self.fetch.poll() is None:
            self.fetch.terminate()
        if self.client:
            try:
                self.client.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass
        self.server.shutdown()
        self.server.server_close()
        self.server.owner = None
        try:
            self.fetch.wait(timeout=2)
        except subprocess.TimeoutExpired:
            self.fetch.kill()
            self.fetch.wait()
        self.reader.join(timeout=0.25)
        self.writer.join(timeout=0.25)


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def setup(self):
        self.request.settimeout(1)
        self.server.owner.client = self.request
        super().setup()

    def do_GET(self):
        stream = self.server.owner
        if self.path != stream.path or stream.started:
            self.send_error(404)
            return
        stream.started = True
        stream.ready.wait()
        try:
            if stream.error:
                self.send_error(502)
                return
            self.send_response(200)
            self.send_header("Content-Type", stream.kind)
            if stream.length is not None:
                self.send_header("Content-Length", str(stream.length))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.connection.settimeout(15)
            self.connection.setsockopt(socket.SOL_SOCKET, socket.SO_SNDBUF, 16384)
            while block := stream.queue.take():
                self.wfile.write(block)
        except OSError:
            pass
