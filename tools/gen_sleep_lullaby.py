#!/usr/bin/env python3
"""Sleep lullaby (slice 3.32): a short original music-box tune played on the way to the next day.
FluidSynth and the TimGM6mb soundfont were not available when it was made, so it is synthesised directly
(sine partials with a bell decay, a soft low pad, 32 kHz, a short echo). Needs numpy, scipy and ffmpeg.
Writes godot/assets/bgm/bgm_sleep.ogg (one-shot, ~10 s, it does not loop)."""
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from scipy.io import wavfile

OUT = Path(__file__).resolve().parent.parent / "godot" / "assets" / "bgm" / "bgm_sleep.ogg"
RATE = 32000
BPM = 92
BEAT = 60.0 / BPM
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(name: str) -> int:  # "E5" -> 76
    return 12 * (int(name[-1]) + 1) + NAMES[name[0]] + (1 if "#" in name else 0)


# 3/4, four bars. (start beat, length in beats, note)
MELODY = [
    (0, 1, "E5"), (1, 1, "G5"), (2, 1, "E5"),
    (3, 2, "D5"), (5, 1, "C5"),
    (6, 1, "D5"), (7, 1, "E5"), (8, 1, "D5"),
    (9, 3, "C5"),
]
# bass: one chord per bar (root, fifth, third), rolled as a slow arpeggio on beats 0, 1, 2
CHORDS = [("C3", "G3", "E4"), ("G2", "D3", "B3"), ("F2", "C3", "A3"), ("C3", "G3", "E4")]
TOTAL = 12 * BEAT + 2.6  # four bars and the ring-out


def bell(freq: float, length: float, vel: float, buf: np.ndarray, start: float) -> None:
    n = int((length + 1.4) * RATE)
    t = np.arange(n) / RATE
    tone = np.sin(2 * np.pi * freq * t) + 0.35 * np.sin(2 * np.pi * freq * 2 * t) * np.exp(-t * 5) + 0.12 * np.sin(2 * np.pi * freq * 3.01 * t) * np.exp(-t * 9)
    env = np.exp(-t * (1.9 if freq > 300 else 1.1)) * np.minimum(1.0, t / 0.004)
    i = int(start * RATE)
    seg = tone * env * vel
    buf[i:i + n] += seg[: len(buf) - i]


def main() -> None:
    buf = np.zeros(int(TOTAL * RATE) + RATE * 2)
    for beat, length, name in MELODY:
        bell(440.0 * 2 ** ((midi(name) - 69) / 12), length * BEAT, 0.34, buf, beat * BEAT)
    for bar, chord in enumerate(CHORDS):
        for k, name in enumerate(chord):
            bell(440.0 * 2 ** ((midi(name) - 69) / 12), BEAT, 0.2, buf, (bar * 3 + k) * BEAT)
    audio = buf[: int(TOTAL * RATE)]
    # echo, fade the last 2 s, normalise to -3 dBFS peak
    d = int(0.28 * RATE)
    audio = audio + 0.28 * np.concatenate([np.zeros(d), audio[:-d]])
    fade = int(2.0 * RATE)
    audio[-fade:] *= np.linspace(1, 0, fade) ** 1.5
    audio *= 10 ** (-3 / 20) / np.max(np.abs(audio))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / "s.wav"
        wavfile.write(wav, RATE, (audio * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "libvorbis", "-q:a", "5", str(OUT)], check=True)
    print("wrote", OUT, f"{TOTAL:.1f}s")


if __name__ == "__main__":
    main()
