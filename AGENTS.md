# AGENTS.md — Aura Bridge

Instructions for an agent installing or maintaining Aura Bridge on a
person's Windows machine. Human hands-on setup is in
`docs/human-setup.md`; config keys in `docs/configuration.md`.

## What this is

A single PowerShell loop (`aura-bridge.ps1`) that polls a JSON state
endpoint (`{"seats":[{"id":"...","state":"..."}]}`) and drives ASUS
Aura motherboard / LED-strip colors from the reported availability
states. It only reflects posted state; it never invents state.
Unknown/unposted renders grey.

## Hard rules

- **Sole writer.** Acquiring the Aura SDK does not lock out other
  lighting writers. Before declaring the bridge working, confirm:
  Windows Dynamic Lighting ambient lighting is **off**
  (`HKCU\Software\Microsoft\Lighting`, `AmbientLightingEnabled` = 0),
  and Armoury Crate's own Aura effect is static/off. Back up the
  registry key (`reg export`) before changing it, and record the
  prior value so the change is reversible.
- **Eyes verify, records don't.** The SDK has no color readback;
  `last-applied.json` proves what was sent, not what the case shows.
  A correct record with fading or gradient colors on the case means
  a second writer (ambient HAL, Armoury effect), not a bridge bug.
  Ask the human what the case actually shows, held over several
  minutes, before claiming success.
- **Re-assert stays short.** `refreshSeconds` defaults to 60. Do not
  raise it to "reduce writes" — the frequent re-assert is what wins
  zones back from any residual writer.
- **Color packing is RGB.** `($r -shl 16) -bor ($g -shl 8) -bor $b`.
  The BGR variant shipped in v0.1.0 and hid behind sage green, whose
  red/blue channels are near-equal; test with blue and amber, not
  green.
- **Config, not code.** Machine-specific values (state URL, seat ids,
  colors) live in `aura-bridge.config.json` beside the script. Never
  commit a real config, log, or `last-applied.json`.
- **Restart handover is expected.** Stopping the bridge releases the
  SDK hold; Armoury may briefly reclaim zones (fading colors) until
  the bridge re-acquires and re-applies. Steady-state fading minutes
  after a correct apply is a different fault — see sole writer above.

## Install / maintain

1. Confirm the Aura Game SDK answers at
   `http://127.0.0.1:27339/AuraSDK` (Armoury Crate installed).
2. Sole-writer checklist above.
3. Copy `aura-bridge.config.example.json` to
   `aura-bridge.config.json`; set `stateUrl` and seat ids.
4. Elevated PowerShell: `.\install-aura-bridge.ps1` (logon task,
   Interactive, Highest). Config is read once at start — restart the
   task after edits.
5. Verify: task Running, log shows `acquired; devices: ...` and
   `applied ...`, `last-applied.json` colors match the posted states,
   and the human confirms solid colors on the case over several
   minutes.
6. Tests: `python tests/test_config.py` (config sanity only; there is
   no SDK simulator — say so rather than pretending otherwise).

## Troubleshooting map

| Symptom | Likely cause |
| --- | --- |
| Zone fades purple/red/rainbow | Armoury Crate effect still active |
| Strip gradient, greenish ends | Dynamic Lighting ambient HAL writing |
| Blue shows yellow, amber shows blue | BGR packing (pre-v0.1.1) |
| Acquire result 13 | Stale SDK hold; bridge releases + retries once |
| Colors frozen, log sparse failures | State endpoint unreachable; last color kept by design |
