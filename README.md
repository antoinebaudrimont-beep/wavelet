# Wavelet

Wavelet is a touch-friendly Internet radio for Linux. Pick a station, switch
between Bluetooth and built-in speakers, or leave the full-screen clock on
while you listen. Tested on an iPhone 7 running Omarchy A on Orchard Linux.

[Quick start](#start-and-stop) | [Station library](#starter-library) | [Audio outputs](#outputs-and-bluetooth)

## Desktop themes

Wavelet follows the current Omarchy wallpaper and uses the desktop palette
for accents such as the volume slider. Here's Pepper 96.6 in six themes.

![The same player in Retro 82, Nord, Tokyo Night, Gruvbox, Catppuccin Latte and Vantablack](docs/screenshots/themes.webp)

<details>
<summary>Explore the player, clock, favorites and audio controls</summary>

### Now Playing

| Retro 82 with Dusk Guardian | Tokyo Night with the Omakub wallpaper |
| --- | --- |
| ![Pepper 96.6 with a stag at sunset](docs/screenshots/01-player-landscape.webp) | ![Pepper 96.6 with a striped sunset and palm trees](docs/screenshots/tokyo-night-omakub.webp) |

### Portrait controls

| Now Playing | Station library | Reorder favorites |
| --- | --- | --- |
| ![France Inter player](docs/screenshots/02-player-portrait.webp) | ![French stations with France Inter selected](docs/screenshots/03-library-portrait.webp) | ![Favorite stations with move up and down buttons](docs/screenshots/08-favorites.webp) |

### Clock mode

![Full-screen clock with FM4 and previous, stop and next controls](docs/screenshots/05-clock-landscape.webp)

### Audio and stations

| Choose an output | Filter and manage stations |
| --- | --- |
| <img src="docs/screenshots/07-bluetooth.webp" width="300" alt="Two Bluetooth speakers and the built-in speakers"> | <img src="docs/screenshots/09-countries.webp" width="300" alt="Country filters and station import and export options"> |

</details>

*Screenshots use the Wavelet interface with simulated playback and speaker connections.*

## Start and stop

Existing installations keep the pocket-dashboard launcher filename,
executable and settings paths. Run `./install-launcher` once after updating
to refresh the displayed name without creating another entry.

Open **Wavelet** from the Omarchy A application launcher.
The user-local desktop entry points to this checkout. To recreate it after
moving the checkout, run `./install-launcher` from the new location. It
writes `pocket-dashboard.desktop` in the user's applications directory
(normally `~/.local/share/applications`). Keep the checkout in place.

Alternatively, run in a terminal as the logged-in desktop user.

```sh
cd ~/Projects/pocket-dashboard
./pocket-dashboard
```

No build, package installation or elevated privileges are needed on the
target. The checkout is the application. On another Linux desktop provide
qml6, Qt Quick Controls, Layouts, Qt Core, Qt Multimedia with its FFmpeg
backend and native PipeWire output, PipeWire with WirePlumber, pw-config,
pipewire-pulse, pactl, curl, util-linux flock, Python 3.11+ and PyGObject (Gio,
GLib and GLibUnix). Bluetooth uses BlueZ on the system bus. Use a
private writable XDG runtime directory. The supplied SVG is the launcher icon.
The launcher defaults to software rendering
and uses the session display. Over SSH it falls back to wayland-0 when
available. Exit code 73 means another launcher instance holds the lock.

1. Use **All stations** to choose France, Austria, Greece, Other or
   **Manage stations**. The heart beside search opens global favorites.
   Tap the magnifier to open or dismiss search. Tap a row to select it.
   During playback this immediately replaces the current stream.
2. Tap the output header. Select the intended speaker and check system
   mute and volume. Set a low level in the desktop before listening.
   Wavelet never writes system volume or mute.
3. Press the circular Play button. Radio gain defaults to 15% with a cubic
   curve. The previous setting returns at up to 35%. The slider and speaker icon
   affect only the radio. Stop cancels
   streaming and pending playback retries. No station starts on launch.
4. The expand icon opens Now Playing with clock, programme or track when
   supplied, output and transport. Tap the clock icon for a larger
   clock and discreet controls.
   Both views request full screen. Library opens and returns maximized
   without native decorations. Bar visibility depends on the compositor.
   The list icon goes back. Swipe horizontally across the station area or
   tap Previous or Next to follow the filtered playable list. A heart
   toggles a favorite. Use the up and down arrows in Favorites to reorder
   independently of library order. Long press a favorite to edit.
   The top-right X or Ctrl+Q closes the app.
5. Press + to add a name, direct public HTTP(S) audio URL and country.
   Prefer HTTPS. Use the overflow button or long press to edit or delete.
   Deletion requires confirmation. Changing or deleting the playing URL
   stops playback. A website, playlist or login page is unsupported.
   Never store credentials or tokens. Keyboard focus, Space and arrow
   keys are available.

Stations, favorite ranks, selected station, country, favorites filter,
view and radio gain are stored under
`$XDG_CONFIG_HOME/pocket-dashboard.ini` (normally
`~/.config/pocket-dashboard.ini`). Invalid station data blocks automatic
migration. Close and back up the file before repairing it. No directory
lookup, audio recording, microphone access or persistent audio cache.

## Station exchange and artwork

Use the country menu and scroll to **Export stations** or **Import stations**.
Both use the configuration directory above. Export creates
`stations-export.json` without overwriting an existing file. For import,
copy a library to `stations-import.json`. Review the names and links, then
tap **Add stations** or close to cancel. Conflicting names (case insensitive)
or matching URLs keep the first entry, including its favorite status.
New entries append. No import starts playback or downloads artwork.

Version 1 uses UTF-8 JSON with these exact fields. Array order is library
order. Rank is a unique zero-based integer across all entries, used for
favorite order. Use France, Austria, Greece or Other. Limit files to
500 stations and 512 KiB. Invalid rows reject the entire import.

```json
{"version":1,"stations":[
  {"name":"Example","url":"https://example.org/live","country":"Other","favorite":true,"rank":0}
]}
```

Only share public direct HTTP(S) links. Names are limited to 80 characters
and URLs to 2048. Login syntax is rejected. Export omits disabled placeholders,
settings, artwork, device and runtime data. It refuses custom query strings
except the public starter query `id=openapi`, and recognizable credential
patterns in paths. Arbitrary private information in names or opaque paths
cannot be identified reliably. Review before sharing.

For optional artwork, put small, permitted official PNGs in
`$XDG_CONFIG_HOME/pocket-dashboard-logos/` (normally
`~/.config/pocket-dashboard-logos/`) and restart. Match the station name
exactly, e.g. `FIP.png`. The local cache accepts up to 64 files of 64 KiB
each. Qt requests 52-pixel thumbnails. A signal icon covers missing art.
No third-party logos are bundled or fetched.

## Starter library

Version 2 appends the Greek entries once to an existing version 1 library.
It leaves previous edits, deletions, order, custom stations and favorites
intact. A matching name (case insensitive) or exact URL keeps the user's
entry. Existing unclassified stations are matched by preset name or URL,
otherwise placed in Other. New installations receive both sets. Names and
metadata support Unicode. Unavailable entries appear only in Manage
stations. No station is contacted until Play.

### France, Austria and Other

| Station | Official source |
| --- | --- |
| France Inter, France Culture, France Info, FIP | [Radio France Open API liveStream fields](https://developers.radiofrance.fr/doc/tutorial-by-example/list-brands) |
| Radio Nova | [Radio Nova player data-stream](https://www.nova.fr/) |
| FM4 | [FM4 frequencies and streams](https://fm4.orf.at/story/frequenzen-streams100/fm4-frequenzen-und-streams) |
| Oe1 | [Oe1 Webradio FAQ](https://oe1.orf.at/faq) |
| Oe3, Radio Wien | [ORF Sound](https://sound.orf.at/) and [player configuration](https://sound.orf.at/assets/index-sBT6Xhxs.js) |
| BBC World Service | [BBC listening guide](https://help.bbc.com/hc/en-us/articles/42652680528659-Update-on-access-to-BBC-Sounds-outside-the-UK) and [web player](https://www.bbc.com/audio/play/live/bbc_world_service) |

The nine direct URLs in `radio/Library.js` returned HTTP 200 and audio/mpeg
to header-only checks on 2026-12-25. ORF Sound publishes the live template
`https://orf-live.ors-shoutcast.at/{station}-{quality}`, station keys
`oe3` and `wie`, and the 128 kbps MP3 quality `q1a`. The app uses that
quality for all four ORF stations. Recheck with `curl -sSI "URL"` using the
exact URL from Library.js. Headers alone do not verify audio or continuity.

BBC World Service has an international web player. No stable public direct
stream was verified. Its address remains blank in Manage stations.

### Greece

The exact URLs are in [Library.js](radio/Library.js). The table records the
published sources and the final responses to HTTP HEAD with redirects from
this device on 2026-12-25. For the commercial stations, LIVE24 is a
published player directory. Its stream configuration is additional evidence
where the broadcaster page does not expose a static URL. Some station pages
denied automated access. No access controls were bypassed.

| Entry | Source of station or player data | Header result |
| --- | --- | --- |
| ERT First Programme | [ERT News Radio](https://www.ertecho.gr/radio/ertnewsradio/) (the former [Proto](https://www.ertecho.gr/radio/proto/) page redirects here) | 200 audio/mpeg |
| ERT Second Programme | [ERT Deftero](https://www.ertecho.gr/radio/deftero/) | 200 audio/mpeg |
| ERT Third Programme | [ERT Trito](https://www.ertecho.gr/radio/trito/) | 200 audio/mpeg |
| Kosmos 93.6 | [ERT Kosmos](https://www.ertecho.gr/radio/kosmos/) | 200 audio/mpeg |
| ERA Sport | [ERT ERA Sport](https://www.ertecho.gr/radio/eraspor/) | 200 audio/mpeg |
| SKAI 100.3 | [SKAI](https://www.skai.gr/skai-group/) and [LIVE24](https://live24.gr/radio/generic.jsp?sid=1334) | 200 audio/mpeg |
| Melodia 99.2 | [Melodia player](https://www.melodia.gr/player-v2/) and [LIVE24](https://live24.gr/radio/generic.jsp?sid=2016) | 200, no type |
| Derti 98.6 | [Derti](https://derti.gr/) and [LIVE24](https://live24.gr/radio/derti) | 200 audio/aacp |
| Athens Voice 102.5 | [Voice player](https://www.voice1025.gr/wp-content/player/index.html) and [LIVE24](https://live24.gr/radio/athensvoice.jsp) | 404, disabled |
| En Lefko 87.7 | [En Lefko player](https://www.enlefko.fm/player/) and [LIVE24](https://live24.gr/radio/enlefko.jsp?resized=true) | 200, no type |
| Pepper 96.6 | [Pepper](https://www.pepper966.gr/) and [LIVE24](https://live24.gr/radio/pepper) | 200 audio/mpeg |
| Rock FM 96.9 | [Attica Radios player](https://www.atticaradios.gr/rockfm969/listenlive/) | 200, no type |

[Voice Radio continues online](https://www.athensvoice.gr/epikairotita/tv-media/970397/o-voice-radio-sunehizei/).
The station's Radiojar key and LIVE24 agree on
`https://stream.radiojar.com/u52ufw1qayduv`. HEAD may be unsupported.
Manage stations shows the candidate for verification. Save only after
confirming it. Names reflect the requested stations, without a claim about
current FM carriage. No explicit geographic denial was observed for the
eleven 200 responses. Regional or programme restrictions remain possible.
These checks did not request broadcast audio or validate sustained playback.

## Outputs and Bluetooth

Pair each speaker once using Omarchy's Bluetooth panel. Wavelet
lists paired devices advertising the remote A2DP Audio Sink service,
including disconnected devices. It distinguishes identical names by
the end of the address. It uses no vendor SDK, scanning, microphone,
hands-free profile or network speaker protocol.

- Tap the output header and tap a row to choose an output. A checkmark
  identifies the selection. Connection and system level appear below the
  name. Refresh reads the current devices without changing the selection.
  Connect also selects the speaker. Wait for Connected and a system level,
  close the panel and press Play. If audio is unavailable despite a link,
  check the desktop playback profile. The affected speaker row warns of a possible
  amplifier failure. The header flags it only while that output is selected.
- Disconnect requests disconnection of the A2DP profile only. Other
  services may stay connected. Manual disconnection suppresses automatic
  reconnection until Connect or a different selection.
- A lost audio route pauses the radio by closing the live stream and
  cancelling retries. The preferred speaker is retained. The app attempts
  to reconnect when available, with three initial attempts
  (immediate, then minimum intervals of 5 and 15 seconds). Each profile
  call times out after 12 seconds. A successful connection allows 12
  seconds for its A2DP sink to appear before another request.
  If still unavailable, one attempt every five minutes covers speakers
  that return silently. A new Bluetooth availability or connection event
  can advance that attempt after a 30-second minimum gap. Connect retries
  manually. The single pactl subscriber restarts after exit with a delay
  of 2 to 60 seconds. Auto-reconnection never starts playback.
  Press Play to resume live. Switching outputs also requires Play.
- The initial output follows a supported system default. Explicit choices are stored
  per user in `$XDG_CONFIG_HOME/pocket-dashboard-output.json` (normally
  under `~/.config`). Bluetooth preferences use the local paired address.
  If unavailable, the saved choice stays selected. Only local ALSA
  outputs and paired A2DP sinks are offered. No device identifiers belong
  in the repository.

## Internal speaker findings

After updating to linux-orchard-dev-apple-16k 20261227.0956-1 and unmuting
the system, the owner confirmed speaker playback on the Intel iPhone 7
(d101), including Home button use, screen lock and switching to VAPPEBY
and back. The Home button bus now uses i2c-apple-aop.

### Earlier diagnosis

Before the update the owner heard silence. The observed system
sink was unmuted at 75%. Radio at 15% multiplies sample amplitude by
0.003375 (about -49 dB), before sink attenuation and the kernel's -12 dB
cap. This conservative setting can sound quiet. No gain was raised.

The HiFi profile uses the Maggie 48 kHz stereo PCM. The FPGA configured
and the top CS35L26 probed. A silent Qt test confirmed a guarded active
PipeWire link and running PCM. The kernel reported `amplifier btmspk
state 2: status 0xe00002c7` and `Bottom Amp event failed: -5` during
both the owner test interval and silent playback. The affected speaker row flags a
bottom amp failure recorded this boot when the journal is readable.
This confirms a lower-level fault on the bottom channel. It does not
explain the top channel conclusively.

The previous installation bound i2c-home to i2c-gpio. Kernel package
20261224.0957-1 predates the merge of [Orchard Linux #576](https://github.com/OrchardLinux/linux/pull/576),
which resolves Home button contention with the bottom amplifier. That
is a strong match, with a different reported error on the upstream test
device. [#592](https://github.com/OrchardLinux/linux/pull/592) also changes
amplifier initialization. The app leaves speaker protection unchanged.
See the [d101 device notes](https://github.com/OrchardLinux/orchard/blob/main/docs/devices/d101.md),
[speaker implementation](https://github.com/OrchardLinux/linux/pull/76)
and [AOP driver](https://github.com/OrchardLinux/linux/blob/main/drivers/soc/apple/aop-spuapp.c).

Read-only checks on the target:

```sh
wpctl status -n
pactl list short sinks
journalctl -k -b -g 'Bottom Amp|amplifier btmspk|apple-maggie|cs35l26'
readlink /sys/bus/platform/devices/i2c-home/driver
```

## Architecture and recovery

- `Main.qml` loads the radio module. `radio/Radio.qml` and `Library.js`
  own the library and views. `theme/Desktop.qml`, `Glyph.qml` and
  `IconKey.qml` can be reused without the radio.
- `theme/desktop.py` watches Omarchy's
  `~/.local/state/omarchy/current/background` and `theme/colors.toml`
  under that same current directory. Gio coalesces changes. Qt checks a
  small local snapshot every three seconds while the window is active.
  The installed optional vipsthumbnail tool downsizes the large WebP once
  per change to at most 1240 pixels per side in the private runtime
  directory. The launcher removes this preview at exit. Without that
  tool Qt loads a size-limited source directly, with potentially higher
  peak decode memory. The image is cropped to fill without stretching.
  Gradients provide contrast. Missing files use Nord colors. No blur,
  bundled wallpaper, desktop changes, background daemon or sleep inhibitor.
- `audio/Outputs.qml`, `outputs.py` and `session.py` handle A2DP discovery,
  selection, reconnection and PipeWire sink events. The app launches
  with a private PipeWire policy disabling stream fallback, movement,
  relinking and following a changed system default. Qt uses an explicit
  output device. `audio/control.py` tags and checks the actual sink input
  before releasing the mute guard and about every four seconds thereafter.
  The selected node is resolved afresh before each attempt. A route change
  or loss closes the stream, disarms retries and requires Play. Only use
  the launcher script or desktop entry so the guard is active.
- `radio/Playback.qml` owns one Qt Multimedia player. The phone has Qt
  6.12.1 with FFmpeg and native PipeWire output. Its QML playback options
  expose network timeout, intent and probing, without a configurable
  compressed queue or refill watermark. Neither mpv nor libmpv was
  installed. The installed GStreamer lacked the required HTTP and audio
  plugins. The design keeps Qt Quick and the installed decoder, with the
  network producer isolated from the UI.
- `audio/relay.py` launches one curl transfer during playback. Its only
  HTTP listener uses an ephemeral 127.0.0.1 port, an unpredictable path
  and a single decoder request. Only HTTP(S) sources are accepted.
  The source address goes to curl on stdin. The relay strips ICY metadata
  and reports changing titles where available. Metadata may lead audio
  during prefill. Without an ICY title Qt supplies artist, title or genre
  when available. Stop closes the queue, socket and transfer. An old curl
  process gets at most two seconds to terminate before forced cleanup.

### Buffer and watchdog

Adapted from the owner's [mpv-radio-tray implementation](https://github.com/antoinebaudrimont-beep/mpv-radio-tray/tree/main)
and its Bluetooth and computer output tests. The original mpv configuration
requests caching, 15 s network timeout, 16 MiB forward, 1 MiB backward and
10 s read-ahead. Wavelet uses a forward-only in-memory queue for
live audio. There is no seek-back cache.

- Connect timeout is 15 s. Curl also fails a transfer below 1 byte/s
  for 15 s. The queue uses the published ICY bitrate when present,
  clamped to 16-2048 kbit/s. Otherwise it sizes for 128 kbit/s.
  Capacity targets 10 s of compressed bytes with a 16 MiB ceiling
  (160,000 bytes at 128 kbit/s). Initial prefill targets 4 s. After
  750 ms with an empty queue, refill targets 2 s. The producer waits at
  capacity. Qt and the sockets have separate internal buffers.
- The measured relay queue is kept internal. It can reach zero
  while Qt still plays. A real-time feed cannot build arbitrary lead.
  Sizing targets cannot guarantee a buffered duration or continuous audio.
- Connecting awaits the source. Buffering covers prefill and starvation.
  Playing requires advancing decoded position and a verified route. It
  cannot establish physical sound. Recovering covers missing progress,
  communication loss or a pending retry. Disconnected requires deliberate
  restart. Stop returns to Stopped. Error indicates a permanent failure
  such as unsupported media, unavailable URL or access refusal.
- `radio/Watchdog.js` and Playback check every 5 s with 12 s startup
  grace. First progress is due within 40 s including grace. Independent
  limits are 25 s continuous buffering, 25 s missing communication and
  30 s without established progress. Unexpected player stop, stream end
  and network errors also trigger recovery. First retry is immediate,
  then 30, 60, 120, 240 and 300 s, capped at 300 s while requested.
  Sixty seconds of healthy progress or a fresh manual selection and Play
  reset backoff. Stop, output loss and quit cancel pending playback.
- Runtime control files under `$XDG_RUNTIME_DIR/pocket-dashboard-audio`
  are private and transient. Event logs in
  `$XDG_STATE_HOME/pocket-dashboard/radio.log` (normally under
  `~/.local/state`) are limited to 64 KiB and one backup. Only event codes,
  times and transfer exit numbers are logged. No URLs, metadata or device
  identifiers. Repeated input-starved events indicate a dry relay.
  Route-lost indicates a lost or mismatched output.

### Interruption evidence and target measurements

The former direct Qt path lacked a controlled prefill and exhausted its
short retry budget quickly. These are plausible contributors. No trace was
captured during the reported interruptions. The available journal showed
a Bluetooth disconnection and suspend events without a demonstrated link
to the dropouts. The checked PipeWire error counters were zero. There was
no corresponding journal evidence of underruns, A2DP transport failures or
out-of-memory kills. CPU and memory pressure were low at inspection time.
This cannot rule out intermittent Wi-Fi starvation, transport loss, resource
pressure or sleep. The owner can correlate the event log with a future
interruption. No system power, Bluetooth or audio policy was changed.

| Offscreen workload | Before | Refined |
| --- | ---: | ---: |
| Idle after launch | 141.5 MiB | 154.3 MiB |
| Muted synthetic PCM test peak | 148.7 MiB | 166.6 MiB |
| Muted synthetic live MP3, 12 switches and over 60 s progress | unmeasured | 174.4 MiB peak |

Summed RSS on A1778 includes the supervisor, pactl subscriber, QML and
the active curl process when present. Shared pages may count more than
once. Samples exclude the synthetic server and can miss brief process
peaks. The additional cost includes the wallpaper and relay. These are
short target measurements, not a long-term leak or battery assessment.

## Tests and manual acceptance

Run in the desktop user's audio session with other audio idle. Tests use
temporary preferences and synthetic silence, muted with radio gain zero.
The MP3 generator uses installed ffmpeg. No station is contacted. The
disconnect test creates and removes a low-priority temporary PipeWire null
sink. No Bluetooth pairing or system volume changes are needed.

```sh
./tests/run
python3 -B tests/stream.py
python3 -B tests/stream.py --disconnect
python3 -B tests/live.py
python3 -B tests/live.py --watchdog
python3 -B tests/live.py --soak
```

On target, the two Qt suites reported 12 passes including setup and cleanup.
The 12 Python tests cover queue bounds, prefill and refill, local route
identity, multiple paired devices, A2DP-only profile calls, delayed sinks,
bounded reconnection, preference recovery, log rotation and desktop
changes. Qt checks include migration, Unicode, favorites, volume, view
persistence and both views at five sizes from 320x520 to 667x375.
The integration runs exercised metadata, truncation, HTTP 503, retry
cancellation, sink loss without rerouting, 12 rapid switches, a 2.5 s
gap, missing player heartbeat, 60 s healthy reset and cleanup during
playback. Expected disconnect and premature EOF diagnostics are possible.
The launcher rejected a duplicate with exit code 73. The owner subsequently
confirmed Bluetooth audio, Greek stations, satisfactory buffering and
45 minutes of continuous playback. These observations do not establish
reliability under every network or speaker condition.

### Owner acceptance and remaining limitations

M1 was accepted after 45 minutes of continuous playback. The owner reported
satisfactory buffering, working Greek stations, working Bluetooth audio,
playback through screen locking and independent use by another household
member. Bluetooth may occasionally require power cycling the speaker.
Internal speaker playback passed after the Orchard update.

### M1.1 checks on A1778

Run `./tests/run` and `python3 -B tests/stream.py` for focused checks.
The offscreen suites reported 13 Qt passes including setup and cleanup
and 15 Python passes. These cover preferences, ranks, swipes, preview
conflicts, invalid files, routing, late retry policy and subscriber restart.
All three views were sized at five portrait and landscape geometries.
The silent loopback test checked import preview and export, then verified
the same active playback request across player, clock and library changes.

Summed offscreen RSS was 154.7 MiB idle after three seconds and 168.2 MiB
peak with muted PCM (M1 idle 154.3 and PCM 166.6 MiB). For idle, launch
with isolated temporary config, state and runtime directories, retaining
the desktop audio sockets as in tests/stream.py. Sum VmRSS for the launcher
and its children. Stopping only that test session's pactl child produced
one replacement within four seconds. No live station or audible test.

For future manual checks, verify touch and status bar behavior in both
orientations. Reorder favorites, change country, station, view and gain,
then restart and confirm silent restoration. Try a duplicate JSON preview.
At a conservative system level, select VAPPEBY Portable and play an approved
station. Switch views, then power the speaker off and back on after the
initial retries. Confirm no fallback, restored selection and explicit Play.
Verify manual Disconnect stays disconnected until Connect.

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

The restricted M0.1 session could not access PipeWire. Later checks in
the desktop session confirmed the default Maggie speaker route.

## Development

See [ROADMAP.md](ROADMAP.md) for milestones and acceptance criteria and
[AGENTS.md](AGENTS.md) for working rules. Keep credentials, personal data and device-specific configuration out of Git.
Normal operation must run without root privileges.

## License

Wavelet is licensed under the [MIT License](LICENSE).
Third-party wallpapers shown in the screenshots remain the property of their respective owners.
