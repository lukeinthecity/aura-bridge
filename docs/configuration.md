# Configuration

Copy `aura-bridge.config.example.json` to `aura-bridge.config.json`
beside `aura-bridge.ps1`. Every key is optional; omitted keys keep the
defaults below. A missing config file means all defaults (state endpoint
on localhost, seats `agent-1` / `agent-2` / `human`).

| Key | Default | Meaning |
| --- | --- | --- |
| `stateUrl` | `http://127.0.0.1:8110/state.json` | JSON endpoint polled for seat states. Shape: `{"seats":[{"id":"...","state":"..."}]}`. |
| `auraBase` | `http://127.0.0.1:27339/AuraSDK` | ASUS Aura Game SDK REST base. Rarely changes. |
| `pollSeconds` | `20` | Seconds between state polls. |
| `refreshSeconds` | `60` | Re-assert colors at least this often, even unchanged. Short on purpose: the bridge must be the sole writer, and a frequent re-assert wins back any zone another lighting effect touched. |
| `stripSeat` | `agent-1` | Seat id shown on strip/fan devices. |
| `motherboardSeat` | `agent-2` | Seat id shown on all other devices. |
| `stripDevicePattern` | `Strip` | Regex matched against Aura device names to pick strip devices. |
| `presenceSeat` | `human` | Optional human seat for brightness; `""` disables presence dimming. |
| `quietHoursStart` | `22:30` | Quiet-hours start, 24 h `HH:MM` local time. |
| `quietHoursEnd` | `07:30` | Quiet-hours end. Start after end means the window wraps midnight. |
| `quietScale` | `0.25` | Brightness multiplier during quiet hours (0–1). |
| `asleepScale` | `0.15` | Brightness multiplier when the presence seat posts `asleep`. |
| `colors` | see example | Hex color per state. Unknown states use `colors.unknown`. Partial overrides merge over the defaults. |

## Brightness rules, in order

1. Presence seat posts `asleep` → `asleepScale`.
2. Presence seat posts `available`, `working`, or `waiting-next-step`
   → full brightness, even inside quiet hours.
3. Otherwise (no presence seat, or nothing posted) → quiet hours decide:
   `quietScale` inside the window, full outside it.

## Notes

- The bridge reads config once at start; restart the task after editing.
- `last-applied.json` and `aura-bridge.log` are written beside the
  script. Keep the folder somewhere the task's user can write.
- If the state endpoint is unreachable, the last color stays and the
  failure is logged on the first poll and every 30th thereafter.
