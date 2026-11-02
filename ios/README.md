# Mantra Counter — iPhone

iPhone version of the watch counter that counts taps on a Colmi R11C smart ring.
Same idea as the Forerunner app: one big number per day, 365 days of history.

## How counting works

The ring sends no tap event, so the app asks it for one accelerometer reading
at a time (`A1 03`) and counts sudden jumps between readings as taps.
That catches roughly 85–90% of normal thumb taps and nearly all firm ones;
the −1 / +1 buttons fix the rest. Sensitivity is adjustable in Settings
(default 45; lower = softer taps, more false counts).

Close the QRing app first: the ring accepts only one connection at a time.

## Install (no Mac needed)

1. GitHub → **Actions** → **iOS app** → latest green run → download **MantraRing-ipa**, unzip it.
2. Install with [Sideloadly](https://sideloadly.io) on Windows: iPhone on USB,
   drag in `MantraRing.ipa`, sign in with your Apple ID, Start.
3. On the iPhone: Settings → General → VPN & Device Management → trust your Apple ID.
   Settings → Privacy & Security → Developer Mode → on (iPhone restarts).

With a free Apple ID the app stops opening after 7 days; reinstall the same file with Sideloadly.

## Develop

```bash
brew install xcodegen
cd ios && xcodegen generate && open MantraRing.xcodeproj
```

| File | What it does |
| --- | --- |
| `RingPacket.swift` | 16-byte command format, checksum, reply parsing |
| `TapDetector.swift` | Readings → taps (threshold, dead time, settle time) |
| `RingManager.swift` | CoreBluetooth: find, connect, poll, reconnect |
| `CounterStore.swift` | Daily counts, 365 days, saved on the phone |
