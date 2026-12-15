#!/usr/bin/env python3
"""Gera o som do lembrete (App/Sounds/gota.caf): uma gota caindo e um respingo menor.

Sintese pura (senos com altura subindo e volume caindo), sem amostra de terceiros:
nao ha licenca de audio para respeitar. Uso: python3 Tools/make_drop_sound.py
Precisa de afconvert (vem com o macOS) para virar .caf.
"""
import math, struct, subprocess, tempfile, wave, os

RATE = 44100

def bloop(start_hz, end_hz, rise_s, decay_s, length_s, gain):
    """Um 'blop': frequencia sobe rapido (gota na agua) e o volume cai exponencialmente."""
    n = int(RATE * length_s)
    out, phase = [], 0.0
    for i in range(n):
        t = i / RATE
        k = min(t / rise_s, 1.0)
        hz = start_hz + (end_hz - start_hz) * (1 - (1 - k) ** 3)   # sobe e estabiliza
        phase += 2 * math.pi * hz / RATE
        attack = min(t / 0.004, 1.0)                                # 4 ms, evita estalo
        out.append(gain * attack * math.exp(-t / decay_s) * math.sin(phase))
    return out

def mix(total_s, parts):
    buf = [0.0] * int(RATE * total_s)
    for offset_s, samples in parts:
        o = int(RATE * offset_s)
        for i, v in enumerate(samples):
            if o + i < len(buf):
                buf[o + i] += v
    return buf

drop = bloop(520, 1250, 0.07, 0.11, 0.55, 0.80)
splash = bloop(700, 1650, 0.05, 0.07, 0.35, 0.40)
samples = mix(0.9, [(0.0, drop), (0.20, splash)])
peak = max(abs(s) for s in samples)
samples = [s / peak * 0.85 for s in samples]
fade = int(RATE * 0.02)
for i in range(fade):
    samples[-1 - i] *= i / fade

here = os.path.dirname(os.path.abspath(__file__))
dest = os.path.join(here, "..", "App", "Sounds", "gota.caf")
with tempfile.TemporaryDirectory() as tmp:
    wav = os.path.join(tmp, "gota.wav")
    with wave.open(wav, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(s * 32767)) for s in samples))
    subprocess.run(["afconvert", "-f", "caff", "-d", "LEI16@44100", wav, dest], check=True)
print("ok:", os.path.normpath(dest))
