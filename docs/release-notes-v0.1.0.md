# Aura Bridge v0.1.0

First public release. The bridge has run daily since December 2026
driving case LEDs from agent availability state; v0.1.0 is the
generalized, config-driven form of that working utility.

## What's in it

- Single-file PowerShell bridge (`aura-bridge.ps1`), no dependencies
  beyond Windows and the ASUS Aura Game SDK service from Armoury Crate.
- Polls a JSON state endpoint (`{"seats":[{"id","state"}]}`) every 20 s;
  writes colors only on change, re-asserts every 5 minutes.
- Two light zones: LED strip/fans and motherboard, seat ids in config.
- State vocabulary: `available` (sage green), `working` (blue),
  `waiting-next-step` (amber), `limit-until` (red), `asleep` (deep
  violet), `unknown` (grey) — all colors configurable as hex.
- Presence-aware brightness: a human seat posting `asleep` dims to 15%,
  awake restores full; quiet hours (22:30–07:30, 25%) are the fallback.
- Self-healing stale SDK hold (acquire result 13 → release, re-acquire),
  single-instance mutex, clean SDK release on exit, rotating log,
  `last-applied.json` receipt.
- Idempotent installer registering a logon Scheduled Task.

## Requirements

- Windows 10/11, ASUS Aura-capable motherboard/LED strip, Armoury
  Crate / Aura Sync installed (provides the SDK service on
  `127.0.0.1:27339`).
- Something serving the state JSON — an agent board, a script, a static
  file server. The contract is three fields; see the README.

## Honest limits

- Verified on one hardware configuration (TUF GAMING X570-PLUS (WI-FI),
  `Motherboard` + `Motherboard_LED_Strip`). Other Aura devices should
  work through the same SDK calls; device mapping is pattern-based.
- No SDK simulator; tests cover config validity, not hardware.
- Windows only. Other lighting backends are roadmap, not shipped.
