# Aura Bridge v0.1.1

Patch release: fix swapped red/blue channels.

`ConvertTo-AuraColor` packed colors BGR-style
`($b -shl 16) -bor ($g -shl 8) -bor $r`, but the Aura SDK endpoint
interprets the integer as RGB. Intended blue (`working`, #2E6FDB)
showed orange-yellow and intended amber (`waiting-next-step`,
#E8A33D) showed sky blue. Sage green (`available`) hid the bug
because its red and blue channels are near-equal.

Fix is the one-line packing change to
`($r -shl 16) -bor ($g -shl 8) -bor $b`, verified live:
strip/fans #2E6FDB blue, motherboard #E8A33D amber in
`last-applied.json` after restart.

Note: during the brief bridge restart, Armoury Crate's own Aura
effect briefly reclaimed the motherboard (fading purple/red) until
the bridge re-acquired the SDK and re-applied. That is the expected
handover, not a second steady-state writer; the bridge re-asserts
every 5 minutes.
