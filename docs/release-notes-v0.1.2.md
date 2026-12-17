# Aura Bridge v0.1.2

Patch release: the bridge must be the sole writer.

v0.1.1's notes called the Armoury Crate reclaim during restart a
brief handover, "not a second steady-state writer." That was wrong.
After the red/blue fix, the motherboard kept fading blue → purple →
red and the fans showed a gradient (greenish top and bottom, blueish
middle) minutes after a correct apply. Two steady-state writers were
fighting the bridge:

- **Windows 11 Dynamic Lighting ambient lighting**, via ASUS's
  `AacAmbientLighting` HAL (`HKCU\Software\Microsoft\Lighting`,
  `AmbientLightingEnabled` = 1). Screen-adaptive ambient color is
  the strip-gradient signature.
- **Armoury Crate's own Aura effect**, reclaiming the motherboard
  between bridge writes. Acquiring the Aura SDK does not lock either
  of them out.

Changes:

- `refreshSeconds` default 300 → **60** (script and example config):
  the bridge re-asserts colors every minute, so any residual write
  is overwritten within a minute instead of five.
- README Lessons and Quickstart now carry the sole-writer rule and
  the symptom map (fading zone / gradient strip with a correct
  `last-applied.json` = second writer, not a bridge bug).
- New `docs/human-setup.md` — hands-on setup with the sole-writer
  checklist first (ambient lighting off, Armoury effect static/off)
  and eyes-on verification, since the SDK has no color readback.
- New `AGENTS.md` — agent install/maintenance instructions, hard
  rules, and a troubleshooting map.
- `docs/configuration.md` documents why the re-assert stays short.

Verified live on the author's machine: ambient lighting disabled
(registry backed up first), bridge restarted, re-assert confirmed in
the log at 60 s cadence, applied colors blue strip / amber
motherboard. Final visual confirmation is the case itself, held
solid over several minutes — records prove what was sent, eyes prove
what shows.
