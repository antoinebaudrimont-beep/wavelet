import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock, patch
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "audio"))
os.environ.setdefault("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
import session
from radio.exchange import transfer


class Polish(unittest.TestCase):
    def test_late_speaker(self):
        retry = session.Reconnect()
        for t in (0, 5, 20):
            self.assertTrue(retry.request(t, True, False, False))
        self.assertFalse(retry.request(319, True, False, False))
        self.assertTrue(retry.request(320, True, False, False))
        retry.rediscovered(321)
        self.assertFalse(retry.request(340, True, False, False))
        self.assertTrue(retry.request(350, True, False, False))
        retry.rediscovered(410)
        self.assertFalse(retry.request(410, True, False, True))
        self.assertTrue(retry.request(410, True, False, False))

    def test_subscription(self):
        with patch.object(session, 'GLib') as glib, patch.object(session.subprocess, 'Popen') as spawn:
            sub = session.Subscription(Mock())
            sub.start()
            sub.start()
            spawn.assert_called_once()
            glib.child_watch_add.call_args.args[1](spawn.return_value.pid, 0)
            sub.start()
            spawn.assert_called_once()
            glib.timeout_add_seconds.call_args.args[1]()
            self.assertEqual(spawn.call_count, 2)
            sub.close()
            spawn.return_value.terminate.assert_called_once()

    def test_files(self):
        row = dict(name="Été", url="https://example.org/a", favorite=True, country="Other", rank=0)
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for url in ("file:///tmp/x", "https://a:b@example.org", "https://bad..host", "http://host:99999"):
                with self.assertRaises(ValueError):
                    transfer(root, "export", [dict(row, url=url)])
            transfer(root, "export", [dict(row, url=row["url"]+"?token=hidden")])
            export = root / "stations-export.json"
            self.assertFalse(export.exists())
            transfer(root, "export", [row])
            transfer(root, "export", [])
            source = root / "stations-import.json"
            export.rename(source)
            self.assertEqual(transfer(root, "import", None)["rows"], [row])
            for bad in ('{}', 'null', '{"version":1,"stations":[{}]}', 'x'*524289):
                source.write_text(bad)
                with self.assertRaises(ValueError):
                    transfer(root, "import", None)
