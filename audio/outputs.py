"""Output policy. Only use BlueZ paths and PipeWire nodes discovered locally."""
import re

A2DP = "0000110b-0000-1000-8000-00805f9b34fb"
DEVICE = "org.bluez.Device1"
ADAPTER = "org.bluez.Adapter1"


def speakers(objects):
    result = {}
    for path, interfaces in objects.items():
        dev = interfaces.get(DEVICE, {})
        if dev.get("Paired") and A2DP in dev.get("UUIDs", []):
            result[dev["Address"].upper()] = (path, dev)
    return result


def sink_address(sink):
    props = sink["properties"]
    match = re.search(r"(?i)(?:[0-9a-f]{2}[:_]){5}[0-9a-f]{2}",
                      props.get("api.bluez5.address", "") or sink["name"])
    return match[0].replace("_", ":").upper() if match else None


def output_list(objects, sinks, cards, fault=False):
    """Match A2DP by device address, never by alias or a transient node number."""
    rows, wireless = [], {}
    profiles = {c["name"]: c.get("active_profile", "") for c in cards}
    for sink in sinks:
        props = sink["properties"]
        name = sink["name"]
        if name == "auto_null":
            continue
        level = max((v["value"] for v in sink["volume"].values()), default=0)
        info = dict(index=sink.get("index"), node=name, level=round(level * 100 / 65536), muted=sink["mute"])
        if name.startswith("bluez") or props.get("device.api") == "bluez5":
            addr = sink_address(sink)
            if not addr:
                continue
            profile = profiles.get("bluez_card." + addr.replace(":", "_"), "")
            if (profile or props.get("api.bluez5.profile", "")).startswith("a2dp-sink"):
                wireless[addr] = info
        elif props.get("device.api") == "alsa" or props.get("alsa.name") or name.startswith("alsa_output."):
            rows.append(dict(key=name, label=sink["description"], bluetooth=False,
                             fault=fault and "maggie-tdm" in props.get("alsa.name", ""), **info))
    for addr, (_, dev) in speakers(objects).items():
        info = wireless.get(addr) if dev.get("Connected") else None
        rows.append(dict(key=addr, label=dev.get("Alias") or addr, bluetooth=True,
                         connected=bool(dev.get("Connected")), **(info or {"node": ""})))
    return rows


class Reconnect:
    """Three initial attempts, then one per five minutes. Explicit disconnect suppresses retries."""
    delays = (0, 5, 15)

    def __init__(self):
        self.reset()

    def reset(self):
        self.attempts = 0
        self.due = 0
        self.wait_until = 0

    def profile_connected(self, now):
        # ConnectProfile can return before WirePlumber publishes the A2DP sink.
        self.wait_until = now + 12
        self.due = max(self.due, self.wait_until)

    def request(self, now, available, ready, blocked):
        if ready:
            self.reset()
        if ready or blocked or not available:
            return False
        if now < self.due:
            return False
        self.last_attempt = now
        self.attempts = min(len(self.delays), self.attempts + 1)
        self.due = now + 300
        if self.attempts < len(self.delays):
            self.due = now + self.delays[self.attempts]
        return True

    def rediscovered(self, now):
        # A fresh BlueZ availability edge can shorten the long cooldown.
        if self.attempts >= len(self.delays):
            self.due = min(self.due, max(now, self.last_attempt + 30, self.wait_until))
