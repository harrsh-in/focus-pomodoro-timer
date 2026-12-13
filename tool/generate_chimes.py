"""Synthesizes the completion chimes.

Each chime is written twice: assets/sounds/ for in-app playback and
android/app/src/main/res/raw/ for notification channel sounds, so both paths
play the identical file.

Usage: python tool/generate_chimes.py   (standard library only)

Outputs (44.1 kHz, 16-bit mono WAV):
  soft_bell.wav      single struck bell with inharmonic partials
  woodblock.wav      two short wooden knocks
  digital_pulse.wav  three soft electronic beeps
"""

import math
import random
import struct
import wave
from pathlib import Path

RATE = 44100
PEAK = 10 ** (-3 / 20)  # normalize to -3 dBFS
ROOT = Path(__file__).resolve().parent.parent
OUT_DIRS = [
    ROOT / "assets" / "sounds",
    ROOT / "android" / "app" / "src" / "main" / "res" / "raw",
]


def silence(seconds):
    return [0.0] * int(RATE * seconds)


def bell(seconds=2.2, f0=784.0):
    # (frequency ratio, amplitude, decay time constant in seconds)
    partials = [(1.0, 1.0, 0.9), (2.756, 0.35, 0.45), (5.404, 0.12, 0.2)]
    out = []
    for i in range(int(RATE * seconds)):
        t = i / RATE
        attack = min(1.0, t / 0.004)
        out.append(
            attack
            * sum(
                amp * math.exp(-t / tau) * math.sin(2 * math.pi * f0 * ratio * t)
                for ratio, amp, tau in partials
            )
        )
    return out


def knock(seconds=0.14):
    rng = random.Random(7)
    out = []
    for i in range(int(RATE * seconds)):
        t = i / RATE
        tone = 0.8 * math.sin(2 * math.pi * 880 * t) + 0.4 * math.sin(
            2 * math.pi * 1420 * t
        )
        click = rng.uniform(-1, 1) * math.exp(-t / 0.002)
        out.append((tone + 0.5 * click) * math.exp(-t / 0.022))
    return out


def beep(seconds=0.09, freq=1046.5):
    out = []
    n = int(RATE * seconds)
    fade = int(RATE * 0.006)
    for i in range(n):
        t = i / RATE
        env = min(1.0, i / fade, (n - i) / fade)
        # Sine plus a soft third harmonic: digital but not harsh.
        out.append(
            env
            * (
                math.sin(2 * math.pi * freq * t)
                + 0.2 * math.sin(2 * math.pi * 3 * freq * t)
            )
        )
    return out


def write(name, samples):
    peak = max(abs(s) for s in samples) or 1.0
    frames = b"".join(
        struct.pack("<h", int(s / peak * PEAK * 32767)) for s in samples
    )
    for out_dir in OUT_DIRS:
        with wave.open(str(out_dir / name), "wb") as f:
            f.setnchannels(1)
            f.setsampwidth(2)
            f.setframerate(RATE)
            f.writeframes(frames)


def main():
    for out_dir in OUT_DIRS:
        out_dir.mkdir(parents=True, exist_ok=True)
    write("soft_bell.wav", bell())
    write("woodblock.wav", knock() + silence(0.08) + knock() + silence(0.2))
    write(
        "digital_pulse.wav",
        beep() + silence(0.07) + beep() + silence(0.07) + beep() + silence(0.2),
    )


if __name__ == "__main__":
    main()
