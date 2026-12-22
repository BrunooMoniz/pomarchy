#!/usr/bin/env python3
"""Sintetiza efeitos sonoros estilo macOS (lixeira e alertas) em sounds/.

Usa apenas a biblioteca padrão do Python (math, random, struct, wave) para
produzir WAV 48 kHz 16-bit estéreo limpos, reproduzíveis e livres de direitos.
"""
import math
import random
import struct
import wave
from pathlib import Path

SR = 48000
OUT = Path(__file__).resolve().parents[1] / "sounds"


def biquad_bandpass(samples, freq, q):
    w0 = 2.0 * math.pi * freq / SR
    alpha = math.sin(w0) / (2.0 * q)
    b0 = alpha
    b1 = 0.0
    b2 = -alpha
    a0 = 1.0 + alpha
    a1 = -2.0 * math.cos(w0)
    a2 = 1.0 - alpha
    b0 /= a0; b1 /= a0; b2 /= a0; a1 /= a0; a2 /= a0
    x1 = x2 = y1 = y2 = 0.0
    out = []
    for x in samples:
        y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1 = x1, x
        y2, y1 = y1, y
        out.append(y)
    return out


def biquad_highpass(samples, freq, q=0.707):
    w0 = 2.0 * math.pi * freq / SR
    cw = math.cos(w0)
    alpha = math.sin(w0) / (2.0 * q)
    b0 = (1.0 + cw) / 2.0
    b1 = -(1.0 + cw)
    b2 = (1.0 + cw) / 2.0
    a0 = 1.0 + alpha
    a1 = -2.0 * cw
    a2 = 1.0 - alpha
    b0 /= a0; b1 /= a0; b2 /= a0; a1 /= a0; a2 /= a0
    x1 = x2 = y1 = y2 = 0.0
    out = []
    for x in samples:
        y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1 = x1, x
        y2, y1 = y1, y
        out.append(y)
    return out


def write_wav(path: Path, left, right, peak=0.82):
    path.parent.mkdir(parents=True, exist_ok=True)
    mx = max(max(abs(v) for v in left), max(abs(v) for v in right), 1e-6)
    scale = peak / mx
    frames = bytearray()
    for l, r in zip(left, right):
        il = max(-32767, min(32767, int(l * scale * 32767)))
        ir = max(-32767, min(32767, int(r * scale * 32767)))
        frames += struct.pack("<hh", il, ir)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(bytes(frames))


def paper_crinkle(duration_s, bursts, seed, body_freq=620.0):
    """Sintetiza papel amassado realista com múltiplos micro-estalos (crinkles)
    filtrados em faixas de papel (2.2 kHz, 4.4 kHz, 7.2 kHz) e leve ressonância
    de cesto metálico oco."""
    rng = random.Random(seed)
    n = int(SR * duration_s)
    raw_l = [0.0] * n
    raw_r = [0.0] * n
    imp_l = [0.0] * n
    imp_r = [0.0] * n

    for start_s, dur_s, amp, density in bursts:
        i0 = int(start_s * SR)
        length = int(dur_s * SR)
        # Sussurro contínuo de papel dobrando
        for k in range(length):
            idx = i0 + k
            if idx >= n:
                break
            t = k / max(1, length)
            env = math.sin(math.pi * t) ** 1.35 * amp
            # Modulação orgânica lenta para soar como dobras de papel
            mod = 0.65 + 0.35 * math.sin(2.0 * math.pi * (14.0 + 7.0 * t) * (k / SR))
            raw_l[idx] += rng.gauss(0.0, 0.45) * env * mod
            raw_r[idx] += rng.gauss(0.0, 0.45) * env * mod
        # Micro-estalos agudos de vincos no papel (crackle bursts)
        num_cracks = int(dur_s * density)
        for _ in range(num_cracks):
            pos = i0 + int(rng.random() * length)
            if pos >= n - 64:
                continue
            pan = rng.uniform(-0.32, 0.32)
            c_amp = amp * rng.uniform(0.55, 1.45)
            decay = rng.uniform(0.0012, 0.0045) * SR
            for j in range(min(int(decay * 4), n - pos)):
                val = rng.uniform(-1.0, 1.0) * math.exp(-j / decay) * c_amp
                imp_l[pos + j] += val * (1.0 - max(0.0, pan))
                imp_r[pos + j] += val * (1.0 + min(0.0, pan))

    def shape(raw, imp):
        low_paper = biquad_bandpass(raw, 1850.0, 1.2)
        mid_paper = biquad_bandpass(raw, 3900.0, 1.6)
        crisp = biquad_highpass(imp, 2600.0, 0.8)
        crisp_hi = biquad_bandpass(imp, 6400.0, 1.4)
        basket = biquad_bandpass(raw, body_freq, 3.2)
        mixed = []
        for i in range(n):
            fade_out = 1.0 if i < n - int(0.06 * SR) else max(0.0, (n - i) / (0.06 * SR))
            s = (
                0.55 * low_paper[i]
                + 0.85 * mid_paper[i]
                + 0.72 * crisp[i]
                + 0.55 * crisp_hi[i]
                + 0.22 * basket[i]
            ) * fade_out
            mixed.append(s)
        return mixed

    return shape(raw_l, imp_l), shape(raw_r, imp_r)


def gen_trash_empty():
    # Clássico esvaziar lixeira do macOS: 3 rajadas de papel amassado caindo/rasgando (~0.74s)
    bursts = [
        (0.01, 0.19, 0.95, 220),
        (0.14, 0.24, 1.00, 260),
        (0.32, 0.26, 0.78, 190),
        (0.50, 0.18, 0.42, 120),
    ]
    l, r = paper_crinkle(0.74, bursts, seed=20261216, body_freq=540.0)
    write_wav(OUT / "trash-empty.wav", l, r, peak=0.80)


def gen_trash_move():
    # Mover item para a lixeira: 1 vinco rápido de papel + leve queda no cesto (~0.26s)
    bursts = [
        (0.008, 0.11, 0.95, 210),
        (0.085, 0.12, 0.55, 130),
    ]
    l, r = paper_crinkle(0.26, bursts, seed=20261217, body_freq=460.0)
    # Adiciona um leve thump abafado de queda no fundo do cesto
    n = len(l)
    for i in range(int(0.04 * SR), min(n, int(0.16 * SR))):
        t = (i - int(0.04 * SR)) / SR
        thump = math.sin(2.0 * math.pi * (145.0 - 45.0 * t) * t) * math.exp(-t * 28.0) * 0.16
        l[i] += thump
        r[i] += thump
    write_wav(OUT / "trash-move.wav", l, r, peak=0.74)


def gen_alert_tink():
    # Estilo macOS Tink: clique cristalino breve e elegante (~0.28s)
    n = int(SR * 0.28)
    l, r = [], []
    partials = [(1760.0, 1.0, 22.0), (2637.0, 0.55, 28.0), (4186.0, 0.28, 38.0), (5274.0, 0.12, 46.0)]
    for i in range(n):
        t = i / SR
        att = min(1.0, t / 0.0025)
        vl = vr = 0.0
        for f, a, d in partials:
            e = att * math.exp(-t * d) * a
            vl += math.sin(2.0 * math.pi * f * t) * e
            vr += math.sin(2.0 * math.pi * (f * 1.0012) * t) * e
        l.append(vl)
        r.append(vr)
    write_wav(OUT / "alert-tink.wav", l, r, peak=0.65)


def gen_alert_pop():
    # Estilo macOS Pop: bolha/clique macio ascendente (~0.13s)
    n = int(SR * 0.13)
    l, r = [], []
    phase = 0.0
    for i in range(n):
        t = i / SR
        f = 240.0 + 360.0 * (1.0 - math.exp(-t * 42.0))
        phase += 2.0 * math.pi * f / SR
        env = min(1.0, t / 0.004) * math.exp(-t * 34.0)
        s = (math.sin(phase) + 0.22 * math.sin(2.0 * phase)) * env
        l.append(s)
        r.append(s)
    write_wav(OUT / "alert-pop.wav", l, r, peak=0.70)


def gen_alert_glass():
    # Estilo macOS Glass: ressonância vítrea limpa (~0.56s)
    n = int(SR * 0.56)
    l, r = [], []
    partials = [
        (1046.5, 0.70, 6.8),
        (1568.0, 0.50, 8.2),
        (2093.0, 0.42, 9.6),
        (3136.0, 0.22, 13.0),
        (4186.0, 0.10, 18.0),
    ]
    for i in range(n):
        t = i / SR
        att = min(1.0, t / 0.004)
        vl = vr = 0.0
        for f, a, d in partials:
            e = att * math.exp(-t * d) * a
            vl += math.sin(2.0 * math.pi * f * t) * e
            vr += math.sin(2.0 * math.pi * (f * 1.0018) * t + 0.15) * e
        l.append(vl)
        r.append(vr)
    write_wav(OUT / "alert-glass.wav", l, r, peak=0.64)


def gen_alert_basso():
    # Estilo macOS Basso: aviso grave cálido (~0.32s)
    n = int(SR * 0.32)
    l, r = [], []
    for i in range(n):
        t = i / SR
        att = min(1.0, t / 0.008)
        env = att * math.exp(-t * 11.5)
        s = (
            0.85 * math.sin(2.0 * math.pi * 130.8 * t)
            + 0.45 * math.sin(2.0 * math.pi * 196.0 * t)
            + 0.18 * math.sin(2.0 * math.pi * 261.6 * t)
        ) * env
        l.append(s)
        r.append(s)
    write_wav(OUT / "alert-basso.wav", l, r, peak=0.70)


def main():
    gen_trash_empty()
    gen_trash_move()
    gen_alert_tink()
    gen_alert_pop()
    gen_alert_glass()
    gen_alert_basso()
    for p in sorted(OUT.glob("*.wav")):
        print(f"{p.name:20s} {p.stat().st_size:7d} bytes")


if __name__ == "__main__":
    main()
