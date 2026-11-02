"""Generates ios/MantraRing/Resources/bell.wav: a soft singing-bowl tone (own synthesis, no licence).

Run: python3 ios/tools/make_bell.py
"""
import math
import struct
import wave
from pathlib import Path

RATE = 22050
SECONDS = 5.0
BASE = 262.0  # around C4, a warm bowl
# (frequency ratio, loudness, decay seconds) — bowl-like, slightly inharmonic partials
PARTIALS = [(1.0, 1.0, 3.2), (1.003, 0.5, 3.0), (2.71, 0.35, 1.8), (5.15, 0.15, 0.9), (8.4, 0.06, 0.5)]
OUT = Path(__file__).resolve().parent.parent / "MantraRing" / "Resources" / "bell.wav"


def sample(t: float) -> float:
    attack = min(1.0, t / 0.008)
    tone = sum(level * math.exp(-t / decay) * math.sin(2 * math.pi * BASE * ratio * t)
               for ratio, level, decay in PARTIALS)
    fade = min(1.0, (SECONDS - t) / 0.3)
    return attack * fade * tone


def main() -> None:
    frames = [sample(i / RATE) for i in range(int(RATE * SECONDS))]
    peak = max(abs(f) for f in frames)
    gain = 0.6 / peak  # leave headroom, it should be gentle
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT), "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(RATE)
        wav.writeframes(b"".join(struct.pack("<h", int(f * gain * 32767)) for f in frames))
    print(f"wrote {OUT} ({OUT.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
