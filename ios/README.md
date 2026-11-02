# Mantra Counter — iPhone

iPhone version of the watch counter that counts taps on a Colmi R11C smart ring.
Same idea as the Forerunner app: one big number per day, 365 days of history.

## How counting works

On connect the app switches on the ring's own counting mode (the bytes QRing's
"Daily Tasbih" switch sends: `3B 02 02 03 01`). The ring then counts every tap
itself, shows the number on its screen, and reports its running total (`73 25`)
on each tap — so the app's count is exact. No QRing needed.

Three quick taps on the ring (within 1.2 s) start or end a meditation; those
taps are taken back off the count.

Fallback (Settings → Count from → Motion): taps are guessed from the ring's
accelerometer (`A1 03`), about 9 in 10. Recordings of the real ring are
regression tests in `MantraRingTests/Recordings`.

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
