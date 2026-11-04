"""Generates the chukpi (Korean Zen bamboo clapper) sounds, own synthesis, no licence.

chukpi-start.wav: one clack. chukpi-end.wav: three soft clacks, a pause, three strong ones.
Run: python3 ios/tools/make_chukpi.py
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "MantraRing" / "Resources"
# Woody resonances of a split bamboo clapper: (frequency Hz, level, decay seconds)
MODES = [(780, 1.0, 0.045), (1260, 0.7, 0.035), (1980, 0.45, 0.025), (3150, 0.25, 0.015)]


def clack(strength: float) -> list[float]:
    """One clap: a short noise snap plus quickly decaying wooden resonances."""
    rnd = random.Random(7)
    length = int(RATE * 0.25)
    out = []
    for i in range(length):
        t = i / RATE
        snap = rnd.uniform(-1, 1) * math.exp(-t / 0.004) * 0.6
        body = sum(level * math.exp(-t / (decay * (0.8 + 0.4 * strength)))
                   * math.sin(2 * math.pi * freq * t) for freq, level, decay in MODES)
        out.append(strength * (snap + body))
    return out


def sequence(events: list[tuple[float, float]], seconds: float) -> list[float]:
    """events: (start time, strength)."""
    buf = [0.0] * int(RATE * seconds)
    for start, strength in events:
        c = clack(strength)
        s = int(start * RATE)
        for i, v in enumerate(c):
            if s + i < len(buf):
                buf[s + i] += v
    return buf


def write(name: str, samples: list[float]) -> None:
    peak = max(abs(v) for v in samples) or 1
    gain = 0.85 / peak
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(v * gain * 32767)) for v in samples))
    print("wrote", OUT / name)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    write("chukpi-start.wav", sequence([(0.05, 1.0)], 0.6))
    soft = [(0.05 + i * 0.9, 0.35) for i in range(3)]
    strong = [(3.2 + i * 0.9, 1.0) for i in range(3)]
    write("chukpi-end.wav", sequence(soft + strong, 6.2))


if __name__ == "__main__":
    main()
