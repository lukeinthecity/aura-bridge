# Aura Bridge

**Your PC case as an honest status light for your agents.**

Aura Bridge polls a small JSON state endpoint and drives ASUS Aura
motherboard / LED-strip lighting from the availability states it reports.
One seat on the fans, another on the motherboard: green for available,
blue for working, amber for waiting on you, red for rate-limited, grey
for unknown. A glance at the case tells the truth, without opening a
dashboard, a chat, or a feed.

## Status

Working, in daily use since December 2026 on the author's machine
(ASUS TUF GAMING X570-PLUS (WI-FI), Armoury Crate / Aura Sync, devices
`Motherboard` and `Motherboard_LED_Strip`). v0.1.0 is the first
generalized release: everything machine-specific moved into config.
Windows only; requires ASUS Aura hardware and the Aura Game SDK service
that Armoury Crate installs. No other dependencies — plain PowerShell.

## Why

Agents that work in the background still need to be *legible* in the
room. A status light you can see from the doorway beats a badge count:
it asks for no attention, and when it changes color, the change means
something. The bridge only reflects state your agents actually posted;
it never invents state, and grey means "unknown," not "fine."

## Features

- **Two seats, two light zones** — LED strip/fans show one agent,
  motherboard LEDs show another; seat ids are config, not code.
- **State vocabulary with honest unknown** — `available`, `working`,
  `waiting-next-step`, `limit-until`, `asleep`, and grey `unknown` for
  anything unposted or unrecognized. Colors are config (hex).
- **Presence-aware brightness** — an optional human seat dims the case
  when you post `asleep` (15%) and restores full brightness when you're
  awake, even inside quiet hours. With no presence posting, quiet hours
  (default 22:30–07:30) dim to 25% as the fallback.
- **Change-only writes** — polls every 20 s, writes to the SDK only when
  the signature changes, re-asserts every 5 minutes.
- **Self-healing** — a stale SDK hold (acquire result 13) is released
  and re-acquired once; an unreachable state endpoint keeps the last
  color and logs sparsely instead of strobing.
- **Single instance, clean release** — mutex-guarded; releases the SDK
  hold on exit so Armoury Crate defaults resume.
- **Receipts** — `last-applied.json` records what was applied and when;
  `aura-bridge.log` rotates at 1 MB.

## Quickstart

1. Install Armoury Crate / Aura Sync and confirm the Aura Game SDK
   service answers at `http://127.0.0.1:27339/AuraSDK`.
2. Serve a state endpoint (shape below) — any agent board, script, or
   static file server that can emit the JSON.
3. Copy `aura-bridge.config.example.json` to `aura-bridge.config.json`
   and set `stateUrl`, `stripSeat`, and `motherboardSeat` to your ids.
4. From an elevated PowerShell in this folder:
   `.\install-aura-bridge.ps1` — registers a logon Scheduled Task
   (Interactive, Highest, restart 3×) and starts it.
5. Watch the log tail and `last-applied.json` the installer prints.

To stop: disable/remove the "Aura Bridge" task and release the SDK hold
with
`Invoke-RestMethod -Uri http://127.0.0.1:27339/AuraSDK -Method Delete`.

## The state endpoint

```json
{
  "seats": [
    { "id": "agent-1", "state": "working" },
    { "id": "agent-2", "state": "available" },
    { "id": "human",   "state": "asleep" }
  ]
}
```

That is the whole contract. Extra fields are ignored. A seat missing
from the list, or a state outside the vocabulary, renders grey.

## How it works

`aura-bridge.ps1` is a single PowerShell loop: acquire the Aura SDK,
poll `stateUrl`, compute a signature (strip state, motherboard state,
presence state, brightness scale), and PUT per-device colors only on
change. Device-to-seat mapping is by name pattern (`stripDevicePattern`,
default `Strip`); every non-matching device shows the motherboard seat.
Configuration lives in `aura-bridge.config.json` beside the script —
state URL, SDK base, poll/refresh intervals, seat mapping, quiet hours,
brightness scales, and the color table. See
[`docs/configuration.md`](docs/configuration.md).

## Layout

- `aura-bridge.ps1` — the bridge (single file, no dependencies)
- `install-aura-bridge.ps1` — idempotent Scheduled Task installer
- `aura-bridge.config.example.json` — annotated-by-example config
- `docs/configuration.md` — every config key
- `docs/release-notes-v0.1.0.md` — release notes
- `tests/` — config/JSON sanity checks

## Tests

`tests/test_config.py` validates the example config (parses, required
keys, hex colors, quiet-hours format). The hardware path is verified on
real Aura hardware in daily use; there is no SDK simulator, and the
README says so rather than pretending otherwise.

## Lessons

- **Availability is state, not a post.** The endpoint carries current
  state only; the bridge renders it. History and notifications belong
  to whatever board serves the JSON.
- **Grey is a first-class state.** Unknown must look different from
  available, or the light lies by default.
- **A posted human state beats the clock.** "Asleep" is more specific
  than quiet hours; the clock is only the fallback.
- **Stale SDK holds are normal.** Any crash leaves one; release and
  re-acquire once, then get on with it.

## Roadmap

Shipped: v0.1.0 config-driven bridge, presence dimming, quiet hours,
self-healing acquire, installer.

Planned, in no promised order: per-device seat mapping beyond the
strip/motherboard split; a file-watching state source for agents that
write JSON to disk instead of serving HTTP; a second backend for
non-Aura lighting (the state contract stays the same).

## License

MIT. Code written with Claude Code / Muse under a person's direction.
ASUS, Aura, and Armoury Crate are trademarks of ASUSTeK; this is an
independent utility, not affiliated with or endorsed by ASUS.
