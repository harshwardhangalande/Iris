#!/usr/bin/env python3
"""
Synthesizes short (<1s), quiet, non-verbal signature animal cues for Iris companions.
License: MIT License (same as the Iris repository; 100% original procedural synthesis,
zero third-party samples). Outputs AAC .m4a files via macOS /usr/bin/afconvert.
"""

from __future__ import annotations

import argparse
import math
import os
import struct
import subprocess
import tempfile
import wave
from pathlib import Path

SAMPLE_RATE = 44100


def write_wav(path: Path, samples: list[float]) -> None:
    peak = max((abs(s) for s in samples), default=1.0)
    norm = 0.85 / peak if peak > 0.85 else 1.0
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for s in samples:
            v = max(-1.0, min(1.0, s * norm))
            frames.extend(struct.pack("<h", int(v * 32767.0)))
        wf.writeframes(bytes(frames))


def hann(t_norm: float) -> float:
    return 0.5 * (1.0 - math.cos(2.0 * math.pi * max(0.0, min(1.0, t_norm))))


def gen_koa(duration: float = 0.62) -> list[float]:
    """Soft sleepy low wooden-hum 'hmm' sigh (212 Hz -> 180 Hz)."""
    n = int(SAMPLE_RATE * duration)
    out = [0.0] * n
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        tn = i / n
        env = math.pow(math.sin(math.pi * tn), 1.35)
        freq = 212.0 - 32.0 * tn
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        tone = 0.72 * math.sin(phase) + 0.16 * math.sin(2.0 * phase + 0.2) + 0.05 * math.sin(3.0 * phase)
        out[i] = 0.42 * env * tone
    return out


def gen_finley(duration: float = 0.48) -> list[float]:
    """Low dry affectionate otter murmur/purr + muted water drop (185 Hz AM + gentle plip)."""
    n = int(SAMPLE_RATE * duration)
    out = [0.0] * n
    phase = 0.0
    drop_start = int(0.28 * SAMPLE_RATE)
    drop_len = int(0.14 * SAMPLE_RATE)
    drop_phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        tn = min(1.0, i / (0.36 * SAMPLE_RATE))
        purr_env = hann(tn) if i < int(0.36 * SAMPLE_RATE) else 0.0
        am = 0.75 + 0.25 * math.sin(2.0 * math.pi * 22.0 * t)
        freq = 186.0 - 14.0 * tn
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        murmur = purr_env * am * (0.75 * math.sin(phase) + 0.20 * math.sin(2.0 * phase))

        drop = 0.0
        if drop_start <= i < min(n, drop_start + drop_len):
            dt = (i - drop_start) / drop_len
            d_freq = 420.0 + 260.0 * dt
            drop_phase += 2.0 * math.pi * d_freq / SAMPLE_RATE
            d_env = math.sin(math.pi * dt) * math.exp(-3.5 * dt)
            drop = 0.34 * d_env * math.sin(drop_phase)

        out[i] = 0.42 * murmur + drop
    return out


def gen_ollie(duration: float = 0.56) -> list[float]:
    """Muted two-syllable owl 'hoo-hooo' (415 Hz brief -> 372 Hz warm sustain)."""
    n = int(SAMPLE_RATE * duration)
    out = [0.0] * n
    p1 = 0.0
    p2 = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        if t < 0.14:
            tn = t / 0.14
            env = math.sin(math.pi * tn)
            p1 += 2.0 * math.pi * (405.0 + 14.0 * math.sin(math.pi * tn)) / SAMPLE_RATE
            s += 0.36 * env * (0.85 * math.sin(p1) + 0.12 * math.sin(2.0 * p1))
        elif 0.19 <= t < 0.54:
            tn = (t - 0.19) / 0.35
            env = math.pow(math.sin(math.pi * tn), 1.2)
            p2 += 2.0 * math.pi * (382.0 - 16.0 * tn) / SAMPLE_RATE
            s += 0.42 * env * (0.88 * math.sin(p2) + 0.10 * math.sin(2.0 * p2))
        out[i] = s
    return out


def gen_pip(duration: float = 0.28) -> list[float]:
    """Quick upward tree-frog blip-ribbit (295 -> 560 Hz chirp + tiny 620 Hz pop)."""
    n = int(SAMPLE_RATE * duration)
    out = [0.0] * n
    p1 = 0.0
    p2 = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        if t < 0.10:
            tn = t / 0.10
            env = math.sin(math.pi * tn)
            f = 295.0 + 255.0 * (tn * tn)
            p1 += 2.0 * math.pi * f / SAMPLE_RATE
            s += 0.44 * env * (0.80 * math.sin(p1) + 0.20 * math.sin(2.0 * p1))
        elif 0.13 <= t < 0.26:
            tn = (t - 0.13) / 0.13
            env = math.sin(math.pi * tn) * math.exp(-1.5 * tn)
            f = 410.0 + 240.0 * tn
            p2 += 2.0 * math.pi * f / SAMPLE_RATE
            s += 0.38 * env * math.sin(p2)
        out[i] = s
    return out


def gen_barnaby(duration: float = 0.32) -> list[float]:
    """Soft felt paw thump + tiny bright upward bunny chirp."""
    n = int(SAMPLE_RATE * duration)
    out = [0.0] * n
    p_thump = 0.0
    p_chirp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        if t < 0.11:
            tn = t / 0.11
            env = math.sin(math.pi * tn) * math.exp(-3.0 * tn)
            f = 145.0 - 65.0 * tn
            p_thump += 2.0 * math.pi * f / SAMPLE_RATE
            s += 0.42 * env * math.sin(p_thump)
        if 0.12 <= t < 0.29:
            tn = (t - 0.12) / 0.17
            env = math.sin(math.pi * tn)
            f = 640.0 + 130.0 * math.sin(0.5 * math.pi * tn)
            p_chirp += 2.0 * math.pi * f / SAMPLE_RATE
            s += 0.30 * env * (0.85 * math.sin(p_chirp) + 0.15 * math.sin(2.0 * p_chirp))
        out[i] = s
    return out


GENERATORS = {
    "koa": gen_koa,
    "finley": gen_finley,
    "ollie": gen_ollie,
    "pip": gen_pip,
    "barnaby": gen_barnaby,
}


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate Iris companion .m4a cues.")
    parser.add_argument(
        "--out-dir",
        default=str(Path(__file__).resolve().parent.parent / "Sources/Iris/Resources/Sounds"),
        help="Destination folder for .m4a cues",
    )
    parser.add_argument(
        "--characters",
        nargs="+",
        choices=sorted(GENERATORS.keys()),
        default=["koa", "finley"],
        help="Which mascot cue(s) to generate",
    )
    args = parser.parse_args()

    out_dir = Path(args.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        for char in args.characters:
            samples = GENERATORS[char]()
            wav_path = tmp_dir / f"mascot-{char}-cue.wav"
            m4a_path = out_dir / f"mascot-{char}-cue.m4a"
            write_wav(wav_path, samples)
            subprocess.run(
                [
                    "/usr/bin/afconvert",
                    "-f",
                    "m4af",
                    "-d",
                    "aac",
                    "-b",
                    "64000",
                    str(wav_path),
                    str(m4a_path),
                ],
                check=True,
            )
            size_kb = os.path.getsize(m4a_path) / 1024.0
            print(f"Generated {m4a_path.name} ({size_kb:.1f} KB)")


if __name__ == "__main__":
    main()
