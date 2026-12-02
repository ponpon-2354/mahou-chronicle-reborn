#!/usr/bin/env python3
"""Spell hit sounds (slice 3.51): five short synthesized effects, one per attack element.
Fire = a rising blaze with crackle, aqua = splashing water with droplets, ice = a glassy shatter with
high tinkling partials, wind = a blade of air sweeping up, thunder = a crack, crackling bursts and a low rumble.
Plain numpy synthesis with a fixed seed, so the files come out the same every time (like the other tools/gen_*).
Needs numpy, scipy and ffmpeg (libvorbis). Writes godot/assets/sfx/se_spell_<name>.ogg."""
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

RATE = 32000
OUT_DIR = Path(__file__).resolve().parent.parent / "godot" / "assets" / "sfx"
rng = np.random.default_rng(351)


def seconds(length: float) -> np.ndarray:
    return np.arange(int(RATE * length)) / RATE


def noise(length: float) -> np.ndarray:
    return rng.uniform(-1.0, 1.0, int(RATE * length))


def band(x: np.ndarray, low: float, high: float) -> np.ndarray:
    return sosfilt(butter(2, [low, high], btype="band", fs=RATE, output="sos"), x)


def high(x: np.ndarray, cut: float) -> np.ndarray:
    return sosfilt(butter(2, cut, btype="high", fs=RATE, output="sos"), x)


def fade_out(x: np.ndarray, seconds_out: float = 0.02) -> np.ndarray:
    n = int(RATE * seconds_out)
    x[-n:] *= np.linspace(1.0, 0.0, n)
    return x


def place(out: np.ndarray, sound: np.ndarray, at: float) -> None:
    start = int(RATE * at)
    end = min(len(out), start + len(sound))
    out[start:end] += sound[:end - start]


def fire() -> np.ndarray:
    t = seconds(0.9)
    flame = band(noise(0.9), 150, 2200)
    swell = (0.55 + 0.45 * np.abs(np.sin(2 * np.pi * 6.0 * t))) * (0.6 + 0.4 * t / 0.9) * np.minimum(1.0, t / 0.05)
    crackle = np.zeros_like(t)
    for at in rng.uniform(0.0, 0.85, 45):
        place(crackle, rng.uniform(0.4, 1.0) * np.exp(-seconds(0.03) * 400) * high(noise(0.03), 1500), at)
    return fade_out(flame * swell * 0.8 + high(crackle, 1500) * 0.7, 0.25)


def aqua() -> np.ndarray:
    t = seconds(0.7)
    splash = band(noise(0.7), 800, 5000) * np.exp(-t * 9.0) * np.minimum(1.0, t / 0.004)
    out = splash * 0.9
    for at in rng.uniform(0.05, 0.5, 14):
        length = rng.uniform(0.04, 0.09)
        dt = seconds(length)
        f0 = rng.uniform(500.0, 900.0)
        phase = 2 * np.pi * (f0 * dt + (f0 * 2.4 - f0) * dt * dt / (2 * length))  # a chirp up to 2.4 times the pitch
        place(out, np.sin(phase) * np.exp(-dt * 60.0) * rng.uniform(0.35, 0.6), at)
    return fade_out(out, 0.05)


def ice() -> np.ndarray:
    t = seconds(0.6)
    shatter = high(noise(0.6), 4000) * np.exp(-t * 35.0)
    out = shatter * 0.8
    for at in rng.uniform(0.0, 0.15, 6):
        place(out, high(noise(0.02), 3000) * np.exp(-seconds(0.02) * 300.0), at)
    for i, (pitch, rate) in enumerate([(2093.0, 13.0), (3137.0, 16.0), (4186.0, 19.0), (5588.0, 22.0)]):
        tone = np.sin(2 * np.pi * pitch * t) * np.exp(-t * rate) * (0.5 - 0.08 * i)
        place(out, tone * np.minimum(1.0, t / 0.002), 0.02 * i)
    return fade_out(out, 0.03)


def wind() -> np.ndarray:
    t = seconds(0.8)
    out = np.zeros_like(t)
    for k, centre in enumerate(np.geomspace(500.0, 3000.0, 8)):
        when = 0.08 + 0.6 * k / 7.0  # each band peaks later, so the air sweeps upward
        gust = np.exp(-((t - when) ** 2) / (2 * 0.07 ** 2))
        out += band(noise(0.8), centre * 0.85, centre * 1.15) * gust * 6.0
    out *= np.sin(np.pi * np.minimum(t / 0.8, 1.0)) ** 0.8
    return fade_out(out, 0.08)


def thunder() -> np.ndarray:
    t = seconds(1.0)
    crack = noise(1.0) * np.exp(-t * 18.0) + noise(1.0) * np.exp(-t * 150.0)
    out = high(crack, 300) * 0.9
    for at in rng.uniform(0.1, 0.8, 40):
        length = rng.uniform(0.01, 0.03)
        dt = seconds(length)
        place(out, high(noise(length), 1200) * np.exp(-dt * 120.0) * rng.uniform(0.2, 0.9), at)
    rumble = np.sin(2 * np.pi * 55.0 * t) + 0.6 * np.sin(2 * np.pi * 80.0 * t)
    out += rumble * np.exp(-t * 4.0) * 0.35
    return fade_out(out, 0.05)


SOUNDS = {"fire": fire, "aqua": aqua, "ice": ice, "wind": wind, "thunder": thunder}


def write_ogg(name: str, samples: np.ndarray) -> None:
    peak = np.max(np.abs(samples))
    pcm = (samples / peak * 0.85 * 32767).astype(np.int16)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    out = OUT_DIR / ("se_spell_%s.ogg" % name)
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / "se.wav"
        wavfile.write(wav, RATE, pcm)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "libvorbis", "-q:a", "4", str(out)], check=True)
    print("wrote %s (%.2f s)" % (out, len(samples) / RATE))


if __name__ == "__main__":
    for key, make in SOUNDS.items():
        write_ogg(key, make())
