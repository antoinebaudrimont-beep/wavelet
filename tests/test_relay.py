"""Synthetic buffer, log, route and theme checks without any external connections."""
from io import BytesIO
from pathlib import Path
import sys
import tempfile
import threading
import time
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "audio"))
from relay import Reservoir, LOG, LIMIT, Unavailable, configure_log, headers, valid_url
from theme.desktop import desktop_state, Desktop, GLib


class Buffer(unittest.TestCase):
    def test_prefill_refill_and_eof(self):
        queue = Reservoir()
        self.assertEqual(queue.capacity, 160000)
        queue.configure(16)
        self.assertTrue(queue.put(b"a" * 4000))
        self.assertFalse(queue.primed())
        self.assertTrue(queue.put(b"b" * 4000))
        self.assertTrue(queue.primed())
        self.assertEqual(queue.take(), b"a" * 4000)
        self.assertEqual(queue.take(), b"b" * 4000)
        results = []
        worker = threading.Thread(target=lambda: results.append(queue.take()), daemon=True)
        worker.start()
        time.sleep(0.9)
        self.assertTrue(queue.filling)
        self.assertTrue(queue.put(b"c" * 2000))
        self.assertFalse(queue.primed())
        self.assertTrue(queue.put(b"d" * 2000))
        worker.join(timeout=1)
        self.assertEqual(results, [b"c" * 2000 + b"d" * 2000])
        queue.finish()
        self.assertIsNone(queue.take())

    def test_bounds_and_cancel(self):
        queue = Reservoir()
        queue.configure(10**9)
        self.assertLessEqual(queue.capacity, LIMIT)
        queue.configure(16)
        for _ in range(5):
            queue.put(bytes(4000))
        self.assertEqual(queue.size, queue.capacity)
        results = []
        worker = threading.Thread(target=lambda: results.append(queue.put(b"x")), daemon=True)
        worker.start()
        worker.join(timeout=0.1)
        self.assertTrue(worker.is_alive())
        queue.finish(cancel=True)
        worker.join(timeout=1)
        self.assertEqual(results, [False])
        self.assertIsNone(queue.take())

    def test_input(self):
        response = BytesIO(b"HTTP/2 302\r\nLocation: /x\r\n\r\nHTTP/1.1 200 OK\r\nICY-Br: 192\r\n\r\n")
        self.assertEqual(headers(response), {b"icy-br": b"192"})
        with self.assertRaises(ValueError):
            headers(BytesIO(b"HTTP/1.1 503 Busy\r\n\r\n"))
        with self.assertRaises(Unavailable):
            headers(BytesIO(b"HTTP/1.1 451 Restricted\r\n\r\n"))
        for bad in ["file:///tmp/x", "https://a@b", 'https://x/"', "http://host/\n"]:
            self.assertFalse(valid_url(bad))

    def test_bounded_log(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            configure_log(root)
            handler = LOG.handlers[-1]
            try:
                for _ in range(3800):
                    LOG.info("input-starved")
                self.assertEqual(sorted(f.name for f in root.iterdir()), ["radio.log", "radio.log.1"])
                self.assertTrue(all(f.stat().st_size <= 65536 for f in root.iterdir()))
            finally:
                LOG.removeHandler(handler)
                handler.close()


class Wallpaper(unittest.TestCase):
    def test_missing_and_invalid_palette(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.assertEqual(desktop_state(root), {})
            (root/"theme").mkdir()
            (root/"theme/colors.toml").write_text('accent = "#00ffee"\norange = "bad"\n')
            self.assertEqual(desktop_state(root), {"accent": "#00ffee"})

    def test_follow_symlink(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(Path, "home", return_value=Path(tmp)), \
                patch("theme.desktop.subprocess.run", side_effect=FileNotFoundError):
            root = Path(tmp)/".local/state/omarchy/current"
            root.mkdir(parents=True)
            for name in ("wall one.jpg", "next.png"):
                (root/name).touch()
            background = root/"background"
            background.symlink_to("wall one.jpg")
            state = Path(tmp)/"desktop.ini"
            desk = Desktop(state, Path.write_text)
            self.assertIn("wall%20one.jpg", state.read_text())
            background.unlink()
            background.symlink_to("next.png")
            loop = GLib.MainLoop()
            GLib.timeout_add(700, loop.quit)
            loop.run()
            self.assertIn("next.png", state.read_text())
            for watch in desk.watches:
                watch.cancel()
