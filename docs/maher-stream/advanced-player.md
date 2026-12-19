# Advanced Media Player — diagnostics and live-buffer UX, pass 1

Upstream already implements native live/VOD buffering, reconnect/fallback, mpv gradual cushion, session rebuffer counters, hardware decoder telemetry and adaptive quality where supported. This change does not replace those systems.

- Single-flight polling in both diagnostic cards; invalidates old session samples on observed controller/player, channel (desktop), or playback start changes. No extra timers, requests to streaming servers or parallel connections.
- When a platform sample fails, Android clears old statistics and desktop clears its old reading. A stuck native call blocks further diagnostic samples until it returns; playback itself is unaffected by the gate.
- Observation labels report current buffering and available reserve, not a diagnosis of network/server/decoder cause.
- Existing live-buffer options retain their exact values; Arabic explanations clarify delay versus reserve and gradual speed behavior.
- Four tests added for gate, stale sample, buffer observations and preset explanations. Flutter tests/device builds have not run.

Remaining: integration tests with Android/mpv/Aether, verify same-controller stream changes, adaptive quality behavior on supported manifests, subtitle rendering, reconnect and memory/latency measurements under controlled bandwidth. No claim of faster playback or reduced stalls until measured.
