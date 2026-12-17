# Human setup — Aura Bridge

Hands-on setup for the person whose case this is. Agent instructions
are in `../AGENTS.md`; config keys in `configuration.md`.

## Before you start

- Windows PC with ASUS Aura motherboard / LED strip.
- Armoury Crate / Aura Sync installed (it provides the Aura Game SDK
  service the bridge talks to, at `http://127.0.0.1:27339/AuraSDK`).
- Something serving the state JSON — your agent board, a script, or a
  static file server emitting
  `{"seats":[{"id":"agent-1","state":"working"}, ...]}`.

## 1. Make the bridge the sole writer (do this first)

This is the step that decides whether the light tells the truth.
Acquiring the Aura SDK does **not** stop other lighting software from
writing over the bridge. Two known second writers:

1. **Windows Dynamic Lighting ambient lighting.** Settings →
   Personalization → Dynamic Lighting → turn **Ambient lighting**
   off. (ASUS machines run this through an `AacAmbientLighting`
   process; it paints screen-adaptive colors — a strip gradient with
   greenish ends is its signature. The process may still be running
   after you turn ambient off; that's fine, presence is not writing.)
2. **Armoury Crate's own Aura effect.** In Armoury Crate → Aura Sync,
   set the effect to static or off, so its rainbow/fade engine stops
   reclaiming the motherboard between bridge writes.

Skip this and the case will fade and gradient no matter how correct
the bridge's records look.

## 2. Configure

Copy `aura-bridge.config.example.json` to `aura-bridge.config.json`
beside `aura-bridge.ps1`. Set at minimum:

- `stateUrl` — where your seats' states are served.
- `stripSeat` / `motherboardSeat` — which seat shows on the
  fans/strip, which on the motherboard.
- `presenceSeat` — your own seat id if you post availability
  (`asleep` dims the case); `""` disables presence dimming.

Colors, quiet hours, and intervals are in `configuration.md`.
Leave `refreshSeconds` at 60: the bridge re-asserts colors every
minute so any stray write from other software is overwritten quickly.

## 3. Install

From an elevated PowerShell in the folder:

```powershell
.\install-aura-bridge.ps1
```

This registers a logon Scheduled Task ("Aura Bridge", Interactive,
Highest, restart 3×) and starts it. The installer prints the log and
`last-applied.json` paths.

## 4. Verify — with your eyes

The SDK cannot read colors back, so the files only prove what was
*sent*. Verification is looking at the case:

- Fans/strip one solid color, motherboard one solid color, matching
  the posted states (blue working, amber waiting, green available,
  red limited, grey unknown).
- Still solid after several minutes — no fading, no gradient.
- Change a seat's posted state and watch the zone follow within
  ~20 seconds.

Fading or a gradient minutes after a correct `last-applied.json`
means a second writer survived step 1 — go back there before
debugging the bridge.

## Stopping / undoing

- Stop: disable/remove the "Aura Bridge" Scheduled Task, then release
  the SDK hold:
  `Invoke-RestMethod -Uri http://127.0.0.1:27339/AuraSDK -Method Delete`
  Armoury defaults resume.
- Re-enable ambient lighting in Settings if you want it back; nothing
  else was changed on the machine.
