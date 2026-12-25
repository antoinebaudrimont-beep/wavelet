"""Policy and BlueZ command tests with synthetic paired devices only."""
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "audio"))
os.environ.setdefault("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
import session
from outputs import A2DP, ADAPTER, DEVICE, Reconnect, output_list

A = "02:00:00:00:00:01"
B = "02:00:00:00:00:02"
OBJECTS = {
    "/adapter": {ADAPTER: {"Powered": True}},
    "/a": {DEVICE: dict(Address=A, Alias="Room", Paired=True, UUIDs=[A2DP], Connected=True)},
    "/b": {DEVICE: dict(Address=B, Alias="Room", Paired=True, UUIDs=[A2DP])},
    "/ignore": {DEVICE: dict(Paired=True, UUIDs=["other"])},
    "/nearby": {DEVICE: dict(Paired=False, UUIDs=[A2DP])},
}
INTERNAL = dict(name="internal", description="Speakers", mute=False,
                properties={"alsa.name": "maggie-tdm"}, volume={"left": {"value": 49152}})
BT = dict(name="bluez_output.02_00_00_00_00_01.1", properties={}, mute=True,
          volume={"left": {"value": 32768}})
CARD = dict(name="bluez_card.02_00_00_00_00_01", active_profile="a2dp-sink-sbc")


class Outputs(unittest.TestCase):
    def test_only_paired_a2dp(self):
        rows = output_list(OBJECTS, [INTERNAL, BT], [CARD], True)
        self.assertEqual([r["key"] for r in rows], ["internal", A, B])
        self.assertTrue(rows[0]["fault"])
        self.assertEqual(rows[0]["level"], 75)
        self.assertTrue(rows[1]["muted"])
        self.assertEqual(rows[1]["level"], 50)
        self.assertEqual(rows[1]["node"], BT["name"])
        self.assertFalse(rows[2]["node"])
        handsfree = dict(CARD, active_profile="headset-head-unit")
        self.assertFalse(output_list(OBJECTS, [BT], [handsfree])[0]["node"])

    def test_bounded_reconnect(self):
        r = Reconnect()
        self.assertFalse(r.request(0, True, False, True))
        self.assertFalse(r.request(0, False, False, False))
        times = [t for t in range(60) if r.request(t, True, False, False)]
        self.assertEqual(times, [0, 5, 20])
        self.assertFalse(r.request(60, True, True, False))
        self.assertTrue(r.request(61, True, False, False))

    def test_wait_for_sink_and_explicit_reselect(self):
        r = Reconnect()
        self.assertTrue(r.request(0, True, False, False))
        r.profile_connected(3)
        self.assertFalse(r.request(14, True, False, False))
        self.assertTrue(r.request(15, True, False, False))
        r.profile_connected(16)
        self.assertFalse(r.request(17, True, True, False))
        self.assertEqual((r.attempts, r.wait_until), (0, 0))
        self.assertFalse(r.request(20, True, False, True))
        self.assertTrue(r.request(21, True, False, False))

    def test_route_identity(self):
        from control import verified_route
        inputs = [dict(properties={"pocket.instance": "us"}, sink=11),
                  dict(properties={"pocket.instance": "other"}, sink=12)]
        self.assertTrue(verified_route(inputs, "us", 11))
        self.assertFalse(verified_route(inputs, "us", 12))
        self.assertIsNone(verified_route(inputs, "unknown", 12))
        self.assertEqual(output_list({}, [dict(INTERNAL, name="network", properties={})], []), [])

    def test_bluez_loss_then_recovery(self):
        from copy import deepcopy
        objects = deepcopy(OBJECTS)
        bus = Mock()
        bus.call_sync.return_value.unpack.return_value = (objects,)
        sinks = [INTERNAL, BT]
        def fake_run(*args):
            return json.dumps(sinks if args[-1] == "sinks" else [CARD])
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            pref = root / "pref"
            pref.write_text(json.dumps({"key": A, "blocked": False}))
            with patch.multiple(session, PREF=pref, RUNTIME=root, REQUEST=root/"request",
                                STATE=root/"state", run=fake_run), \
                    patch.object(session.Gio, "bus_get_sync", return_value=bus):
                client = session.Session()
                self.assertEqual(client.active_node, BT["name"])
                client.control = Mock()
                params = Mock()
                params.unpack.return_value = (DEVICE, {"Connected": False}, [])
                objects["/a"][DEVICE]["Connected"] = False
                client.properties_changed(bus, "", "/a", "", "", params)
                client.control.lost.assert_called_once()
                client.refresh()
                self.assertEqual(client.active_node, "")
                self.assertEqual(client.losses, 1)
                self.assertEqual(client.key, A)
                self.assertEqual(bus.call.call_args.args[3], "ConnectProfile")
                self.assertEqual(bus.call.call_args.args[7], 12000)
                bus.call.call_args.args[-1](bus, None)
                objects["/a"][DEVICE]["Connected"] = True
                sinks.pop()
                client.refresh()
                self.assertFalse(client.active_node)
                self.assertTrue(json.loads(client.last)["waiting"])
                sinks.append(BT)
                client.refresh()
                self.assertEqual(client.active_node, BT["name"])
                self.assertEqual(client.retry.attempts, 0)
                client.control.read.assert_not_called()
                bus.call.assert_called_once()

    def test_preference_and_profile_commands(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            bus = Mock()
            bus.call_sync.return_value.unpack.return_value = (OBJECTS,)
            def fake_run(*args):
                if args[-1] == "sinks":
                    return json.dumps([INTERNAL])
                if args[-1] == "cards":
                    return "[]"
                return "internal"

            with patch.multiple(session, PREF=root/"preference", RUNTIME=root,
                                REQUEST=root/"request", STATE=root/"state", run=fake_run), \
                    patch.object(session.Gio, "bus_get_sync", return_value=bus):
                first = session.Session()
                session.REQUEST.write_text("[General]\nrequest=1|select|" + B)
                first.refresh()
                self.assertEqual(first.key, B)
                self.assertEqual(first.active_node, "")
                self.assertEqual(bus.call.call_args.args[1:4], ("/b", DEVICE, "ConnectProfile"))
                self.assertEqual(bus.call.call_args.args[4].unpack(), (A2DP,))
                session.REQUEST.unlink()
                reopened = session.Session()
                self.assertEqual(reopened.key, B)
                self.assertFalse(reopened.active_node)
                reopened.pending = None
                session.REQUEST.write_text("[General]\nrequest=2|disconnect|" + B)
                reopened.refresh()
                self.assertEqual(bus.call.call_args.args[3], "DisconnectProfile")
                session.REQUEST.unlink()
                bus.call.reset_mock()
                manual = session.Session()
                self.assertTrue(manual.blocked)
                self.assertFalse(manual.active_node)
                bus.call.assert_not_called()
                session.REQUEST.write_text("[General]\nrequest=3|connect|" + A)
                manual.refresh()
                self.assertEqual(bus.call.call_args.args[1], "/a")
                self.assertEqual(manual.key, A)


if __name__ == "__main__":
    unittest.main()
