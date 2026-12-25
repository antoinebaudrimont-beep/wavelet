"""Start the normal session with an isolated settings directory and test UI."""
import os
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "audio"))
import session

assert os.environ["XDG_RUNTIME_DIR"] == os.environ["XDG_CONFIG_HOME"]
fixture = "live" if "--live" in sys.argv else "disconnect" if "--disconnect" in sys.argv else "stream"
if fixture == "disconnect":
    # The production selector deliberately excludes virtual/network sinks.
    original = session.output_list
    def with_test_output(objects, sinks, cards, fault):
        for sink in sinks:
            if sink["name"] == "pocket_test_null":
                sink["properties"]["alsa.name"] = "mock"
        return original(objects, sinks, cards, fault)
    session.output_list = with_test_output
options = tuple(flag for flag in ("--soak", "--watchdog") if flag in sys.argv)
if "--watchdog" in options:
    # Lose the first generation's heartbeat. The next one must start fresh.
    publish = session.Control.publish
    def drop_first_generation(self, **fields):
        if not hasattr(self, "dropped"):
            self.dropped = self.last
        if self.last != self.dropped:
            publish(self, **fields)
    session.Control.publish = drop_first_generation
session.main((f"tests/{fixture}.qml", "--", *options, sys.argv[1]))
