#!/usr/bin/env python3
"""Level-up jingle (slice 3.25), an original fanfare, rendered the same way as the BGM:
FluidSynth with the TimGM6mb GM soundfont, then 32 kHz, a 10.5 kHz roll-off and a short echo.
Needs fluidsynth, ffmpeg, numpy and scipy. Writes godot/assets/sfx/sfx_levelup.ogg."""
import struct
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, resample_poly, sosfiltfilt

SF2 = "/usr/share/sounds/sf2/TimGM6mb.sf2"
OUT = Path(__file__).resolve().parent.parent / "godot" / "assets" / "sfx" / "sfx_levelup.ogg"
RATE = 32000
LENGTH = 1.7  # seconds
TPB = 480     # ticks per beat; at 120 BPM one second is 960 ticks

# channel: (GM program, volume)
PARTS = {0: (56, 108), 1: (61, 88), 2: (9, 96)}  # trumpet, brass section, glockenspiel
# (channel, start s, length s, MIDI note, velocity)
NOTES = [
    # pickup: three quick rising notes and a turn
    (0, 0.00, 0.09, 72, 100), (0, 0.10, 0.09, 76, 104), (0, 0.20, 0.09, 79, 108),
    (0, 0.30, 0.17, 84, 116), (0, 0.50, 0.09, 81, 100), (0, 0.60, 0.09, 83, 108),
    # landing chord
    (0, 0.70, 0.62, 84, 120),
    (1, 0.30, 0.17, 64, 90), (1, 0.30, 0.17, 67, 90),
    (1, 0.50, 0.18, 65, 88), (1, 0.50, 0.18, 69, 88),
    (1, 0.70, 0.62, 60, 100), (1, 0.70, 0.62, 67, 100), (1, 0.70, 0.62, 76, 100),
    # sparkle over the chord
    (2, 0.70, 0.10, 84, 100), (2, 0.78, 0.10, 88, 96), (2, 0.86, 0.10, 91, 96), (2, 0.94, 0.50, 96, 104),
]


def vlq(value: int) -> bytes:
    out = [value & 0x7F]
    while value > 0x7F:
        value >>= 7
        out.append((value & 0x7F) | 0x80)
    return bytes(reversed(out))


def midi_bytes() -> bytes:
    events = []  # (tick, order, bytes)
    for channel, (program, volume) in PARTS.items():
        events.append((0, 0, bytes([0xC0 | channel, program])))
        events.append((0, 0, bytes([0xB0 | channel, 7, volume])))
    for channel, start, length, note, velocity in NOTES:
        events.append((round(start * 2 * TPB), 2, bytes([0x90 | channel, note, velocity])))
        events.append((round((start + length) * 2 * TPB), 1, bytes([0x80 | channel, note, 0])))
    events.append((round((LENGTH + 0.5) * 2 * TPB), 3, b"\xff\x2f\x00"))
    track = b"\x00\xff\x51\x03" + (500000).to_bytes(3, "big")
    last = 0
    for tick, _, data in sorted(events, key=lambda e: (e[0], e[1])):
        track += vlq(tick - last) + data
        last = tick
    return b"MThd" + struct.pack(">IHHH", 6, 0, 1, TPB) + b"MTrk" + struct.pack(">I", len(track)) + track


def main() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        mid, raw, final = Path(tmp, "j.mid"), Path(tmp, "raw.wav"), Path(tmp, "final.wav")
        mid.write_bytes(midi_bytes())
        subprocess.run(["fluidsynth", "-ni", "-T", "wav", "-O", "float", "-g", "0.750", "-r", "44100",
                        "-o", "synth.reverb.room-size=0.580", "-o", "synth.reverb.damp=0.420",
                        "-o", "synth.reverb.level=0.500", "-o", "synth.reverb.width=0.700",
                        "-o", "synth.chorus.active=0", "-F", str(raw), SF2, str(mid)], check=True, capture_output=True)
        audio = wavfile.read(raw)[1].astype(np.float64)
        audio = resample_poly(audio, 320, 441, axis=0)
        audio = sosfiltfilt(butter(6, 10500, fs=RATE, output="sos"), audio, axis=0)
        audio = audio[: int(LENGTH * RATE)]
        delay = int(0.12 * RATE)
        echo = np.zeros_like(audio)
        echo[delay:] = audio[:-delay]
        audio = audio + 0.16 * echo
        fade = int(0.25 * RATE)
        audio[-fade:] *= np.linspace(1.0, 0.0, fade)[:, None]
        audio *= 10 ** (-1.0 / 20) / np.max(np.abs(audio))  # peak -1 dBFS
        wavfile.write(final, RATE, audio.astype(np.float32))
        OUT.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", str(final), "-c:a", "libvorbis", "-q:a", "6", str(OUT)], check=True)
    print(OUT)


if __name__ == "__main__":
    main()
