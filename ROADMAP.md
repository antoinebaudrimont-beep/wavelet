# Pocket Dashboard - Roadmap

Status: M0 and M1 Internet Radio complete and accepted by the owner.
M2 and M3 have not started. The internal speaker kernel issue remains open.

## Final objective

Build a lightweight, modular desktop companion for repurposed Linux touchscreen devices. The first implementation and validation target is an iPhone 7 running native Omarchy A on Orchard Linux. The application is intended to remain portable to other low-resource Linux devices.

Approved product decisions:

- Portable Linux scope, not an iPhone-only application.
- Private GitHub repository during development.
- Follow the active desktop wallpaper and palette where supported. Use Nord as the portable fallback.
- Development order: Internet Radio, Linux Monitoring, Personal Dashboard.
- Development and validation occur on the iPhone through Codex CLI. SSH from another computer is an acceptable interaction method; code still runs on the target.

The intended interface is a common dashboard with dedicated module views. Touchscreen-first operation and keyboard/mouse support are required; portrait is the primary target and landscape must remain usable. Normal application mode and an optional full-screen/dashboard mode are proposed; startup behavior requires owner approval in M0.

## Milestones

### M0 - Foundation

Deliverables:

- Establish reliable SSH and file transfer workflow; confirm Git and Codex CLI availability.
- Establish Git author identity, private GitHub repository and secure authentication.
- Approve project documents and validate the initial repository.
- Read-only assessment of OS, architecture, memory, storage, display, available UI technologies, audio, network, and power/suspend behavior.
- Verify internal speaker playback at safe volume and evaluate Bluetooth audio if supported and relevant, without making system-wide changes.
- Compare practical architecture options (native UI and lightweight web UI, as appropriate). Recommend a minimal approach using measured device constraints.
- Define module boundaries, shared navigation, configuration and a small testing strategy.
- Record the approved architecture and scope in the project documentation.

Acceptance:

- Target device and communication workflow verified; private GitHub remote verified after owner authorization.
- Audio support and limitations documented with evidence, or explicit owner decision on how to proceed if audio is unavailable.
- Architecture, dependencies, and startup behavior approved by owner.
- No application implementation before M0 acceptance.

### M1 - Internet Radio

Status: Complete. The owner confirmed 45 minutes of continuous playback,
satisfactory buffering, Greek stations, Bluetooth audio, playback through
screen locking and independent use by another household member. Bluetooth
may require speaker power cycling. The internal speaker kernel issue remains
unresolved. Minor graphical refinements are deferred.

Deliverables:

- Reusable desktop theme and wallpaper integration with no desktop writes, plus a user-local launcher.
- A touch-first library and a remembered Now Playing view in portrait and landscape.
- Configurable stations grouped by France, Austria, Greece and Other, global favorites, search and contextual management. Preserve existing data across additions.
- Search/filter configured stations. An external station directory is optional and requires owner approval.
- Playback, stop, separate radio gain and mute, system level indication and available station metadata.
- Bounded read-ahead, measured queue size, progress watchdog, capped retry intervals and bounded diagnostics.
- Prevent overlapping playback and clean up application-owned playback processes.
- Reusable output selection for local speakers and multiple paired A2DP devices. Reconnect the preferred Bluetooth output within bounded attempts. Output loss must disarm playback without fallback.
- Evaluate background playback and screen-lock behavior. No changes to system-wide power policy without approval.

Acceptance:

- A selected owner-approved station starts and stops reliably on the target.
- Station switching, volume, unavailable streams, network interruption and recovery behave predictably.
- Station edits, deletions, favorites, selected view and preferred output persist across app restarts.
- No autoplay after launch or output loss. Verify Bluetooth continuity, loss, reconnection and explicit restart on the paired speaker.
- The wallpaper follows desktop changes where supported. Verify the fallback and both views with long names and metadata.
- No duplicate or orphaned playback processes after switching or exit.
- Touch controls are readable and usable on the iPhone. Idle and playback resource use recorded.
- Document install, run, stop and any hardware limitations; owner accepts before M2.

### M2 - Linux Monitoring

Deliverables:

- Independent monitoring module with a list of explicitly configured machines.
- CPU load/usage, RAM, disk, network, temperatures and fan speeds where the target exposes them.
- Online/offline state, clear staleness indicators and configurable polling.
- Secure read-only data access; local connection configuration and no committed secrets.

Acceptance:

- At least one real authorized remote Linux machine monitored successfully.
- Missing sensors and unreachable machines handled gracefully.
- Refresh behavior bounded; no unbounded polling or overlapping requests.
- Radio continues to operate if monitoring fails.
- Owner approves results before M3.

### M3 - Personal Dashboard and integration

Deliverables:

- Clock and date, local weather, upcoming appointments, tasks and reminders.
- Calendar integration and any other data providers chosen and approved by the owner.
- Shared overview with independent module views and consistent navigation.
- Document configuration, privacy, install/uninstall and supported platforms.

Acceptance:

- All three modules remain independently usable in one application.
- Missing data, expired credentials and unavailable network services are handled gracefully.
- Portrait and landscape usability validated on target hardware.
- Record startup latency, idle and typical-use memory/CPU, thermal observations and known limitations.
- Owner accepts final integrated product.

## Cross-milestone requirements

- Optimize for the initial target's 2 GB RAM and small screen. Measure before setting hard performance budgets.
- Use stable, replaceable module boundaries and lightweight dependencies.
- Normal operation requires no root privileges.
- Store secrets outside the repository. Network access is restricted to what the user authorizes.
- Do not replace Omarchy or modify its core components.
- Keep Git changes reviewable and acceptance criteria evidence-based.

## Out of scope

Local AI inference, VPN or DNS server, custom kernel/driver/bootloader development, cloud infrastructure, unrelated system customizations, public releases, and additional modules until approved.

## Known target constraints

Orchard provides experimental hardware support. Wi-Fi can become unavailable during sleep. The device has an aged battery, and a complete shutdown requires externally initiated boot via USB. Speaker and Bluetooth audio support must be verified on this specific device. These are constraints to design around, not goals to solve through hardware or kernel research.
