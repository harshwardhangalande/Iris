#!/usr/bin/env python3
"""
Synthesizes 100% original MIT-licensed acoustic/chime .m4a audio assets for Iris.
Zero third-party audio samples; uses Python standard library DSP + macOS /usr/bin/afconvert.
"""

from __future__ import annotations

import math
import os
import random
import struct
import subprocess
import tempfile
import wave
from pathlib import Path

SAMPLE_RATE = 44100


def write_wav(path: Path, samples: list[float]) -> None:
    peak = max((abs(s) for s in samples), default=1.0)
    norm = 0.84 / peak if peak > 0.84 else 1.0
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for s in samples:
            v = max(-1.0, min(1.0, s * norm))
            frames.extend(struct.pack("<h", int(v * 32767.0)))
        wf.writeframes(bytes(frames))


def soft_attack(t: float, attack: float = 0.012) -> float:
    if t <= 0:
        return 0.0
    if t >= attack:
        return 1.0
    return 0.5 * (1.0 - math.cos(math.pi * (t / attack)))


def render_notes(
    notes: list[tuple[float, float, float, str]],
    total_duration: float,
) -> list[float]:
    n = int(SAMPLE_RATE * total_duration)
    out = [0.0] * n
    for start, freq, amp, timbre in notes:
        i0 = int(start * SAMPLE_RATE)
        rem = n - i0
        phase_mod = 0.0
        phase = 0.0
        for j in range(max(0, rem)):
            t = j / SAMPLE_RATE
            if t > total_duration - start:
                break
            att = soft_attack(t, 0.008 if timbre != "flute" else 0.04)
            if timbre == "bell":
                env = att * math.exp(-3.4 * t)
                mod = 0.55 * math.exp(-10.0 * t) * math.sin(2.0 * math.pi * freq * 2.756 * t)
                val = 0.78 * math.sin(2.0 * math.pi * freq * t + mod) + 0.22 * math.exp(-6.0 * t) * math.sin(2.0 * math.pi * freq * 2.0 * t)
            elif timbre == "harp":
                env = att * math.exp(-4.6 * t)
                val = (
                    0.68 * math.sin(2.0 * math.pi * freq * t)
                    + 0.24 * math.exp(-7.0 * t) * math.sin(2.0 * math.pi * freq * 2.0 * t)
                    + 0.10 * math.exp(-12.0 * t) * math.sin(2.0 * math.pi * freq * 3.0 * t)
                )
            elif timbre == "piano":
                env = att * math.exp(-3.8 * t)
                val = (
                    0.65 * math.sin(2.0 * math.pi * freq * t)
                    + 0.25 * math.exp(-6.5 * t) * math.sin(2.0 * math.pi * freq * 2.0 * t)
                    + 0.10 * math.exp(-14.0 * t) * math.sin(2.0 * math.pi * freq * 3.0 * t)
                )
            elif timbre == "twinkle":
                env = att * math.exp(-6.2 * t)
                val = 0.72 * math.sin(2.0 * math.pi * freq * t) + 0.28 * math.sin(2.0 * math.pi * freq * 2.0 * t)
            elif timbre == "flute":
                dur_n = 0.34
                if t > dur_n:
                    break
                env = soft_attack(t, 0.045) * math.sin(math.pi * min(1.0, t / dur_n))
                vib = 1.0 + 0.006 * math.sin(2.0 * math.pi * 4.8 * t)
                phase += 2.0 * math.pi * freq * vib / SAMPLE_RATE
                val = 0.82 * math.sin(phase) + 0.14 * math.sin(2.0 * phase)
            elif timbre == "coin":
                env = att * math.exp(-7.5 * t)
                val = 0.80 * math.sin(2.0 * math.pi * freq * t) + 0.18 * math.exp(-18.0 * t) * math.sin(2.0 * math.pi * freq * 2.5 * t)
            elif timbre == "pad":
                env = soft_attack(t, 0.05) * math.exp(-2.8 * t)
                val = 0.70 * math.sin(2.0 * math.pi * freq * t) + 0.25 * math.sin(2.0 * math.pi * freq * 1.5 * t)
            else:  # "crystal"
                env = att * math.exp(-5.0 * t)
                val = 0.76 * math.sin(2.0 * math.pi * freq * t) + 0.20 * math.exp(-9.0 * t) * math.sin(2.0 * math.pi * freq * 2.0 * t)
            fade_tail = min(1.0, max(0.0, (total_duration - (start + t)) / 0.04))
            out[i0 + j] += amp * env * fade_tail * val
    return out


def gen_bubbles(ascending: bool) -> list[float]:
    dur = 0.42
    n = int(SAMPLE_RATE * dur)
    out = [0.0] * n
    freqs = [(380.0, 620.0), (520.0, 860.0)] if ascending else [(760.0, 480.0), (540.0, 340.0)]
    offsets = [0.0, 0.13]
    for idx, (f0, f1) in enumerate(freqs):
        t0 = offsets[idx]
        d = 0.16
        i0 = int(t0 * SAMPLE_RATE)
        phase = 0.0
        for j in range(int(d * SAMPLE_RATE)):
            if i0 + j >= n:
                break
            tn = j / (d * SAMPLE_RATE)
            freq = f0 + (f1 - f0) * (tn ** 0.8)
            phase += 2.0 * math.pi * freq / SAMPLE_RATE
            env = math.sin(math.pi * tn) * math.exp(-2.2 * tn)
            out[i0 + j] += 0.42 * env * math.sin(phase)
    return out


def gen_whoosh(ascending: bool) -> list[float]:
    dur = 0.52
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(42 if ascending else 99)
    raw = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    out = [0.0] * n
    lp1 = 0.0
    lp2 = 0.0
    for i in range(n):
        tn = i / n
        cutoff = (0.04 + 0.14 * math.sin(math.pi * tn)) if ascending else (0.16 * (1.0 - 0.65 * tn) + 0.03)
        lp1 += cutoff * (raw[i] - lp1)
        lp2 += cutoff * (lp1 - lp2)
        env = (math.sin(math.pi * tn) ** 1.4)
        out[i] = 0.55 * env * lp2
    return out


def gen_tick(freq: float, dur: float, pitch_drop: float = 0.0) -> list[float]:
    n = int(SAMPLE_RATE * dur)
    out = [0.0] * n
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        tn = i / n
        f = freq * (1.0 - pitch_drop * tn)
        phase += 2.0 * math.pi * f / SAMPLE_RATE
        env = soft_attack(t, 0.002) * math.exp(-32.0 * t)
        out[i] = 0.48 * env * math.sin(phase)
    return out


SOUNDS: dict[str, list[float]] = {
    # Break Themes (10 pairs)
    "bell-start": render_notes([(0.00, 659.25, 0.42, "bell"), (0.14, 987.77, 0.36, "bell")], 0.95),
    "bell-end": render_notes([(0.00, 987.77, 0.36, "bell"), (0.15, 659.25, 0.42, "bell")], 0.95),
    "bubbles-start": gen_bubbles(True),
    "bubbles-end": gen_bubbles(False),
    "coin-prefix": render_notes([(0.00, 783.99, 0.42, "coin"), (0.09, 1174.66, 0.44, "coin")], 0.52),
    "coin-suffix": render_notes([(0.00, 1174.66, 0.40, "coin"), (0.10, 1567.98, 0.42, "coin")], 0.52),
    "flute-start": render_notes([(0.00, 523.25, 0.36, "flute"), (0.18, 659.25, 0.40, "flute")], 0.68),
    "flute-end": render_notes([(0.00, 659.25, 0.36, "flute"), (0.18, 523.25, 0.40, "flute")], 0.68),
    "harp-start": render_notes([(0.00, 523.25, 0.32, "harp"), (0.08, 659.25, 0.32, "harp"), (0.16, 783.99, 0.32, "harp"), (0.24, 1174.66, 0.34, "harp")], 0.95),
    "harp-end": render_notes([(0.00, 1174.66, 0.32, "harp"), (0.08, 783.99, 0.32, "harp"), (0.16, 659.25, 0.32, "harp"), (0.24, 523.25, 0.34, "harp")], 0.95),
    "original-start": render_notes([(0.00, 587.33, 0.40, "crystal"), (0.14, 880.00, 0.42, "crystal")], 0.85),
    "original-end": render_notes([(0.00, 880.00, 0.38, "crystal"), (0.14, 587.33, 0.42, "crystal")], 0.85),
    "piano-start": render_notes([(0.00, 349.23, 0.32, "piano"), (0.08, 523.25, 0.34, "piano"), (0.16, 659.25, 0.36, "piano")], 0.90),
    "piano-end": render_notes([(0.00, 659.25, 0.32, "piano"), (0.09, 523.25, 0.34, "piano"), (0.18, 349.23, 0.36, "piano")], 0.90),
    "twinkle-start": render_notes([(0.00, 783.99, 0.34, "twinkle"), (0.09, 987.77, 0.34, "twinkle"), (0.18, 1174.66, 0.36, "twinkle")], 0.72),
    "twinkle-end": render_notes([(0.00, 1174.66, 0.34, "twinkle"), (0.09, 987.77, 0.34, "twinkle"), (0.18, 783.99, 0.36, "twinkle")], 0.72),
    "v2-break-start": render_notes([(0.00, 440.00, 0.34, "pad"), (0.12, 659.25, 0.36, "crystal")], 0.95),
    "v2-break-end": render_notes([(0.00, 659.25, 0.34, "pad"), (0.12, 440.00, 0.36, "crystal")], 0.95),
    "whoosh-start": gen_whoosh(True),
    "whoosh-end": gen_whoosh(False),
    # Reminder & Micro-Delight Cues (6 files)
    "reminder-blink": render_notes([(0.00, 880.00, 0.30, "twinkle"), (0.09, 1046.50, 0.32, "twinkle")], 0.34),
    "reminder-posture": render_notes([(0.00, 440.00, 0.36, "crystal"), (0.10, 659.25, 0.38, "crystal")], 0.50),
    "reminder-ticked": gen_tick(960.0, 0.06, 0.25),
    "reminder-custom-touch": gen_tick(460.0, 0.07, 0.38),
    "reminder-custom-glow": render_notes([(0.00, 523.25, 0.36, "crystal"), (0.04, 783.99, 0.30, "crystal")], 0.44),
    "reminder-custom-chime": render_notes([(0.00, 659.25, 0.34, "bell"), (0.11, 987.77, 0.36, "bell")], 0.72),
}


def main() -> int:
    repo_root = Path(__file__).resolve().parent.parent
    out_dir = repo_root / "Sources" / "Iris" / "Resources" / "Sounds"
    out_dir.mkdir(parents=True, exist_ok=True)

    # Clear legacy .mp3 / .m4a files first so zero old third-party files remain
    for old in list(out_dir.glob("*.mp3")) + list(out_dir.glob("*.m4a")):
        old.unlink()

    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        for name, samples in SOUNDS.items():
            wav_path = tmp_dir / f"{name}.wav"
            m4a_path = out_dir / f"{name}.m4a"
            write_wav(wav_path, samples)
            subprocess.run(
                ["/usr/bin/afconvert", "-f", "m4af", "-d", "aac", "-b", "128000", str(wav_path), str(m4a_path)],
                check=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
    print(f"Generated {len(SOUNDS)} original MIT .m4a sound files in {out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
