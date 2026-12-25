# Pocket Dashboard

Pocket Dashboard is a planned lightweight companion for Linux touchscreens.
The first target is an iPhone 7 (A1778, d101) running Omarchy A on Orchard
Linux. The Nord interface will prioritize portrait touch input while supporting
landscape, keyboard and mouse use.

Planned modules in development order are Internet Radio, Linux Monitoring
and Personal Dashboard. Each should remain usable if another module fails.

## M0 - Foundation

M0.1 and M0.2 are complete. The owner accepted M0.3a Git preparation.
There is no application to build or run. Implementation requires M0 acceptance.
Architecture, dependencies, playback engine and startup behavior remain open.

At M0.1, the local main branch had no commits, author configuration or
remotes. M0.2 set the repository-local author name to Antoine Baudrimont.
M0.3a set the repository-local GitHub noreply email and added .gitignore.
Neither gh nor ssh was on PATH during M0.2. Private GitHub setup remains
pending and authentication is unverified.

## M0.1 device observations

| Check | Result |
| --- | --- |
| System | Omarchy rolling, Linux 7.4.0-orchard-apple-16k, aarch64 |
| RAM | 1.91 GiB total, 1.36 GiB available |
| Project filesystem | 29 GiB total, 24 GiB available |
| ALSA | iPhone 7 card, hw:0,0 cs42l71-xsp playback and capture, hw:0,1 maggie-tdm playback |
| Audio tools | pipewire, wpctl and aplay available, mpv absent from PATH |

Repeat with these read-only checks on the target.

```sh
cat /etc/os-release
uname -smr
grep -E '^Mem(Total|Available):' /proc/meminfo
df -h .
cat /proc/asound/cards /proc/asound/pcm
command -v pipewire wpctl aplay mpv
wpctl status
```

The restricted session reported D-Bus errors and could not connect to
PipeWire. Routing remains unknown. No audio was played. Internal speaker
and Bluetooth output require verification with an owner-approved source
at low volume. Wi-Fi may drop during sleep, interrupting radio streams.

## Development

See [ROADMAP.md](ROADMAP.md) for milestones and acceptance criteria and
[AGENTS.md](AGENTS.md) for working rules. Keep development private and
credentials, personal data and device-specific configuration out of Git.
Normal operation must run without root privileges.
