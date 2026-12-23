#!/usr/bin/env python3
"""Make every sound in the Godot game from scratch: no recordings, no samples, nothing to license.

    python3 tools/make_sounds.py

Writes the effects and the two music loops as WAV into godot-src/audio/. The music's .import files
set QOA compression and a forward loop, so the web build stays small and the loops don't click. The music uses Japanese scales: a koto made with the Karplus-Strong plucked-string
method, a breathy flute in place of a shakuhachi, and taiko drums made from pitched-down sine thumps.
Everything is seeded, so running it again gives the same files.
"""
import os
import wave

import numpy as np

SR = 22050
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "godot-src", "audio")
rng = np.random.default_rng(1600)


def t_of(sec):
    return np.arange(int(sec * SR)) / SR


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def env(n, a=0.002, d=0.3, curve=1.0):
    """Quick attack, exponential-ish decay over d seconds."""
    t = np.arange(n) / SR
    e = np.minimum(1, t / max(a, 1e-4)) * np.exp(-t / max(d, 1e-4) * curve)
    return e


def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def pluck(f, sec, bright=0.5, decay=0.996):
    """Karplus-Strong plucked string (koto / shamisen)."""
    n = int(sec * SR)
    p = max(2, int(SR / f))
    buf = rng.uniform(-1, 1, p)
    buf = lowpass(buf, 1500 + 6000 * bright)
    out = np.zeros(n)
    for i in range(n):
        j = i % p
        v = buf[j]
        out[i] = v
        buf[j] = decay * 0.5 * (v + buf[(j + 1) % p])
    # a little body: the koto's bridge thump
    out[: min(n, 300)] += np.sin(2 * np.pi * f * 0.5 * t_of(300 / SR))[: min(n, 300)] * env(min(n, 300), 0.001, 0.004) * 0.4
    return out / (np.max(np.abs(out)) + 1e-9)


def flute(notes, bpm, vib=5.2):
    """Breathy flute line: notes = [(midi or None, beats)]. Glides into each note like a shakuhachi."""
    beat = 60.0 / bpm
    total = sum(b for _, b in notes) * beat
    n = int(total * SR)
    freq = np.zeros(n)
    amp = np.zeros(n)
    pos = 0
    last = None
    for m, b in notes:
        k = int(b * beat * SR)
        seg = slice(pos, pos + k)
        if m is None:
            freq[seg] = hz(last) if last else 440
            amp[seg] = 0
        else:
            f1 = hz(m)
            f0 = hz(last) if last else f1
            glide = min(k, int(0.07 * SR))
            fr = np.full(k, f1)
            fr[:glide] = np.linspace(f0 * 0.985 if f0 == f1 else f0, f1, glide)
            freq[seg] = fr
            a = np.ones(k)
            att = min(k, int(0.09 * SR))
            rel = min(k, int(0.12 * SR))
            a[:att] = np.linspace(0, 1, att) ** 0.7
            a[k - rel:] *= np.linspace(1, 0.15, rel)
            # swell on long notes
            if b >= 2:
                a *= 0.8 + 0.2 * np.sin(np.linspace(0, np.pi, k))
            amp[seg] = a
            last = m
        pos += k
    t = np.arange(n) / SR
    vibr = 1 + 0.006 * np.sin(2 * np.pi * vib * t) * np.minimum(1, (t % 2.0))
    phase = 2 * np.pi * np.cumsum(freq * vibr) / SR
    tone = np.sin(phase) + 0.22 * np.sin(2 * phase) + 0.08 * np.sin(3 * phase)
    breath = highpass(lowpass(rng.normal(0, 1, n), 3500), 900) * 0.16
    a_s = lowpass(amp, 30)
    return (tone + breath) * a_s


def taiko(sec=0.9, f0=110, f1=48, hard=1.0):
    n = int(sec * SR)
    t = np.arange(n) / SR
    f = f1 + (f0 - f1) * np.exp(-t / 0.05)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.001, 0.22 * hard)
    skin = lowpass(rng.normal(0, 1, n), 1800) * env(n, 0.0005, 0.02) * 0.6 * hard
    return body + skin


def rim(sec=0.12):
    n = int(sec * SR)
    x = highpass(rng.normal(0, 1, n), 2000) * env(n, 0.0005, 0.012)
    x += np.sin(2 * np.pi * 1800 * t_of(sec)) * env(n, 0.0005, 0.02) * 0.5
    return x


def bell(f, sec, partials=((1, 1), (2.76, 0.5), (5.4, 0.3), (8.9, 0.15)), d=0.8):
    t = t_of(sec)
    x = np.zeros(len(t))
    for r, a in partials:
        x += a * np.sin(2 * np.pi * f * r * t) * np.exp(-t / (d / (0.6 + r * 0.25)))
    return x * env(len(t), 0.001, 99)


def later(x, sec, n):
    """x starting sec seconds in, in a buffer n samples long."""
    y = np.zeros(n)
    mix_into(y, x, sec, wrap=False)
    return y


def mix_into(buf, x, at, gain=1.0, wrap=True):
    s = int(at * SR) % len(buf) if wrap else max(0, int(at * SR))
    if len(x) > len(buf):
        x = x[: len(buf)]
    end = s + len(x)
    if end <= len(buf):
        buf[s:end] += x * gain
    elif wrap:
        k = len(buf) - s
        buf[s:] += x[:k] * gain
        rest = x[k:] * gain
        buf[: len(rest)] += rest[: len(buf)]
    else:
        buf[s:] += x[: len(buf) - s] * gain


def norm(x, peak=0.9):
    return x / (np.max(np.abs(x)) + 1e-9) * peak


def fade_out(x, sec):
    k = min(len(x), int(sec * SR))
    x = x.copy()
    x[len(x) - k:] *= np.linspace(1, 0, k)
    return x


def write_wav(name, x, peak=0.85):
    x = norm(x, peak)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    return path


# ---------------------------------------------------------------- effects
# Every pitched effect sits in the music's own key, the in scale on D (D Eb G A Bb), and leans on
# wood, bamboo, koto and a singing bowl (rin) rather than bright little bells, so the game stays calm.
IN_NOTES = [62, 63, 67, 69, 70, 74, 75, 79, 81, 82, 86]


def rin(f, sec, d=1.6, soft=1.0):
    """A temple singing bowl struck with a padded mallet: a warm low tone with slow beating partials."""
    t = t_of(sec)
    x = np.zeros(len(t))
    for r, a, dd in ((1, 1.0, 1.0), (2.71, 0.32, 0.55), (5.15, 0.10 * soft, 0.3), (8.3, 0.03 * soft, 0.18)):
        beat = 1 + 0.35 * np.sin(2 * np.pi * (0.9 + r * 0.4) * t)  # the bowl's slow wobble
        x += a * np.sin(2 * np.pi * f * r * t) * np.exp(-t / (d * dd)) * beat
    x *= np.minimum(1, t / 0.004)
    thud = lowpass(rng.normal(0, 1, len(t)), 700) * np.exp(-t / 0.01) * 0.15
    return x + thud


def drop(f0, sec=0.22):
    """A drop of water into a stone basin (suikinkutsu): a soft round tone that bends up and fades."""
    t = t_of(sec)
    f = f0 * (1 + 0.45 * (1 - np.exp(-t / 0.025)))
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.06) * np.minimum(1, t / 0.002)
    x += np.sin(2 * np.pi * f0 * 0.5 * t) * np.exp(-t / 0.03) * 0.25
    return lowpass(x, 3000)


def effects():
    # wheel peg: a light bamboo flap, short enough to fire many times a second
    n = int(0.045 * SR)
    tick = lowpass(highpass(rng.normal(0, 1, n), 700), 3500) * env(n, 0.0003, 0.005) * 0.6
    tick += np.sin(2 * np.pi * 1250 * t_of(0.045)) * env(n, 0.0003, 0.007) * 0.5
    tick += np.sin(2 * np.pi * 440 * t_of(0.045)) * env(n, 0.0003, 0.012) * 0.6
    write_wav("tick", lowpass(tick, 4500), 0.6)

    # button tap: a soft knock on hollow bamboo
    n = int(0.09 * SR)
    t = t_of(0.09)
    click = np.sin(2 * np.pi * 520 * t) * env(n, 0.0006, 0.022) + np.sin(2 * np.pi * 1180 * t) * env(n, 0.0005, 0.008) * 0.3
    click += lowpass(rng.normal(0, 1, n), 1600) * env(n, 0.0003, 0.004) * 0.25
    write_wav("click", lowpass(click, 4000), 0.45)

    # a reel lands: a koto pluck, warmer and fuller for better rarities, with a singing bowl
    # under the rare ones (all in the music's key)
    for r in range(6):
        sec = 1.0 + 0.3 * r
        root = IN_NOTES[min(len(IN_NOTES) - 4, r)]
        x = pluck(hz(root), sec, 0.42 + 0.05 * r) * 0.8
        x += later(pluck(hz(root + 7), sec - 0.04, 0.45), 0.04, len(x)) * 0.45
        if r >= 2:
            x += rin(hz(root), sec, d=0.6 + 0.2 * r, soft=0.6) * (0.2 + 0.06 * r)
        if r >= 4:
            for k, m in enumerate([root + 5, root + 7, root + 12]):
                x += later(pluck(hz(m), sec - 0.1 * (k + 1), 0.5), 0.1 * (k + 1), len(x)) * 0.4
        write_wav("land%d" % r, lowpass(fade_out(x, 0.2), 3600 + 300 * r), 0.75)

    # chest lid flies open: rising whoosh and a shimmer
    sec = 0.8
    n = int(sec * SR)
    t = t_of(sec)
    noise = rng.normal(0, 1, n)
    sweep = np.zeros(n)
    a = 0.0
    for i in range(n):
        c = 400 + 4000 * (i / n) ** 1.5
        k = np.exp(-2 * np.pi * c / SR)
        a = (1 - k) * noise[i] + k * a
        sweep[i] = a
    sweep *= np.sin(np.pi * np.minimum(1, t / sec)) ** 1.2
    shim = rin(hz(74), sec, d=0.5, soft=0.5) * 0.35 + later(rin(hz(81), sec - 0.12, d=0.45, soft=0.5), 0.12, n) * 0.25
    write_wav("open", lowpass(sweep, 3200) * 1.6 + shim, 0.7)

    # sword clash: bright metal partials over a noisy hit
    def sweep(x, f0, f1, q=0.7):
        """Band-pass that glides from f0 to f1 Hz (state-variable filter): the air a blade cuts through."""
        n = len(x)
        fs = f0 * (f1 / f0) ** (np.arange(n) / max(1, n - 1))
        ic1 = ic2 = 0.0
        y = np.zeros(n)
        k = 1.0 / max(q, 0.05)
        for i in range(n):
            g = np.tan(np.pi * min(fs[i], SR * 0.45) / SR)
            a1 = 1 / (1 + g * (g + k))
            v1 = a1 * ic1 + g * a1 * (x[i] - ic2)
            v2 = ic2 + g * v1
            ic1 = 2 * v1 - ic1
            ic2 = 2 * v2 - ic2
            y[i] = v1
        return y

    def slash(sec=0.34, f0=6500, f1=1400, peak=0.42, body=0.35, low=1.0, edge=1.0, edge_f=1.0):
        """Sword slash: a whoosh of filtered air, the blade's crisp bite and steel hiss, then a soft cut.
        No long ringing metal (he heard the old metal hits as clanking bells)."""
        n = int(sec * SR)
        t = t_of(sec)
        p = peak * sec
        e = np.where(t < p, (t / p) ** 1.6, np.exp(-(t - p) / (sec * 0.22)))
        air = sweep(rng.normal(0, 1, n), f0, f1, 0.55) * e
        silk = sweep(rng.normal(0, 1, n), f0 * 1.6, f1 * 2.2, 0.35) * e * 0.35
        x = air + silk
        # the cut: a short, soft low thump where the blade lands
        k = int(0.09 * SR)
        tt = t_of(k / SR)
        cut = (np.sin(2 * np.pi * (95 * low) * tt) * np.exp(-tt / 0.03) * 0.6
               + lowpass(rng.normal(0, 1, k), 900) * np.exp(-tt / 0.018) * 0.5)
        mix_into(x, cut * body, p, wrap=False)
        # the blade itself, so it slices and isn't only wind: a crisp bite as the edge meets,
        # then a bright steel hiss that rises and fades fast (narrow noise, not a ringing bell)
        x *= 0.85
        k = int(0.16 * SR)
        tt = t_of(k / SR)
        bite = highpass(rng.normal(0, 1, k), 2500) * np.exp(-tt / 0.012) * 0.9
        hiss = sweep(rng.normal(0, 1, k), 3000 * edge_f, 8000 * edge_f, 4.0)
        hiss *= np.minimum(1, tt / 0.004) * np.exp(-tt / 0.07) * 2.4
        sing = (np.sin(2 * np.pi * 3170 * edge_f * tt) * 0.5 + np.sin(2 * np.pi * 4730 * edge_f * tt) * 0.35) * np.exp(-tt / 0.03) * 0.18
        mix_into(x, (bite + hiss + sing) * edge, max(0.0, p - 0.012), wrap=False)
        return lowpass(x, 9000)

    write_wav("hit", slash(), 0.7)
    write_wav("hurt", slash(0.36, 4800, 900, 0.45, 0.6, 0.8, 0.8, 0.85), 0.7)
    sec = 0.6
    crit = slash(sec, 8000, 1100, 0.3, 0.2, 1.0, 1.0, 1.1)
    crit = crit + later(slash(0.42, 7000, 900, 0.35, 0.8, 0.75, 1.2, 0.95), 0.13, len(crit)) * 1.1
    write_wav("crit", crit, 0.85)

    # dodge: short air swish
    sec = 0.3
    n = int(sec * SR)
    sw = highpass(lowpass(rng.normal(0, 1, n), 5000), 1200) * np.sin(np.pi * t_of(sec) / sec) ** 2
    write_wav("swish", sw, 0.5)

    # coins and the dojo: two water drops into a stone basin, not a bright ding
    sec = 0.32
    c = drop(hz(74), sec)
    c = c + later(drop(hz(81), sec - 0.07), 0.07, len(c)) * 0.7
    write_wav("coin", c, 0.45)

    # boss gong
    sec = 3.0
    t = t_of(sec)
    g = np.zeros(len(t))
    for r, a, d in ((1, 1, 1.8), (1.48, 0.5, 1.3), (2.03, 0.35, 1.0), (2.77, 0.2, 0.7), (3.6, 0.1, 0.5), (4.9, 0.05, 0.35)):
        g += a * np.sin(2 * np.pi * 78 * r * t * (1 + 0.004 * np.exp(-t / 0.3))) * np.exp(-t / d)
    g *= np.minimum(1, t / 0.01)
    g += taiko(sec, 90, 40, 1.5) * 0.6
    write_wav("gong", fade_out(g, 0.4), 0.85)

    # ambush: a whistling arrow, two hard drum hits and drawn steel, over a low clashing pluck
    sec = 1.6
    x = np.zeros(int(sec * SR))
    wn = int(0.45 * SR)
    wt = t_of(0.45)
    fr = 2600 - 1400 * (wt / 0.45) ** 2
    whistle = np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.sin(np.pi * wt / 0.45) ** 1.5 * 0.5
    whistle += highpass(rng.normal(0, 1, wn), 3000) * np.sin(np.pi * wt / 0.45) ** 2 * 0.25
    mix_into(x, whistle, 0.0, 0.8, wrap=False)
    mix_into(x, taiko(0.9, 120, 42, 1.8), 0.42, 1.2, wrap=False)
    mix_into(x, taiko(0.9, 110, 40, 1.8), 0.58, 1.1, wrap=False)
    mix_into(x, slash(0.5, 7000, 1000, 0.3, 0.7), 0.5, 0.9, wrap=False)
    for m in (38, 39, 45):
        mix_into(x, pluck(hz(m), 1.0, 0.8), 0.6, 0.5, wrap=False)
    write_wav("ambush", fade_out(x, 0.3), 0.9)

    # victory: an unhurried koto run up the in scale, settling on a bowl and a soft drum
    sec = 2.6
    x = np.zeros(int(sec * SR))
    for k, m in enumerate([62, 67, 69, 70, 74, 79, 81]):
        mix_into(x, pluck(hz(m), 1.3, 0.45) * (0.55 + 0.04 * k), 0.1 * k, wrap=False)
    for m in (62, 69, 74):
        mix_into(x, pluck(hz(m), 1.6, 0.5), 0.85, 0.5, wrap=False)
    mix_into(x, rin(hz(74), 1.7, d=1.0, soft=0.5), 0.85, 0.35, wrap=False)
    mix_into(x, taiko(0.8), 0.85, 0.35, wrap=False)
    write_wav("win", lowpass(fade_out(x, 0.4), 3500), 0.8)

    # defeat: low drum and a falling flute
    sec = 2.6
    x = np.zeros(int(sec * SR))
    mix_into(x, taiko(1.2, 80, 35, 1.6), 0.0, 1.0, wrap=False)
    fl = flute([(69, 1), (67, 1), (62, 2.5)], 90)
    mix_into(x, fl * 0.6, 0.35, wrap=False)
    write_wav("lose", fade_out(x, 0.4), 0.8)

    # level up and the kago pop-up: one singing bowl and a slow open koto chord, like a shrine bell,
    # not a run of bright bells (he heard the old one as a slot machine)
    sec = 2.4
    x = np.zeros(int(sec * SR))
    mix_into(x, rin(hz(62), 2.2, d=1.4), 0.0, 0.7, wrap=False)
    for k, m in enumerate([50, 57, 62, 69]):
        mix_into(x, pluck(hz(m), 1.8, 0.35), 0.05 + 0.14 * k, 0.45, wrap=False)
    write_wav("level", lowpass(fade_out(x, 0.5), 2800), 0.7)

    # picking a kago: a soft splash into a stone basin and a few low droplets, then a warm low koto
    # chord and a breath of bamboo flute rising to the home note. No bowl or high notes: he heard the
    # old one as too bell like, and wanted it calm but still satisfying to collect.
    sec = 2.4
    n = int(sec * SR)
    x = np.zeros(n)
    m = int(0.5 * SR)
    tt = t_of(0.5)
    body = highpass(lowpass(rng.normal(0, 1, m), 1400), 220)
    body *= np.minimum(1, tt / 0.012) * np.exp(-tt / 0.09)      # a soft splash, rounded at the start
    gulp = np.sin(2 * np.pi * np.cumsum(130 * (1 + 0.7 * (1 - np.exp(-tt / 0.05)))) / SR) * np.exp(-tt / 0.07) * 0.6
    mix_into(x, body + gulp, 0.0, 0.5, wrap=False)
    for at, note, g in ((0.10, 67, 0.35), (0.21, 62, 0.3), (0.34, 69, 0.22)):
        mix_into(x, drop(hz(note), 0.25), at, g, wrap=False)
    for k, mm in enumerate([50, 57, 62]):
        mix_into(x, pluck(hz(mm), 1.9, 0.22), 0.16 + 0.07 * k, 0.42, wrap=False)
    fl = flute([(69, 0.5), (74, 2.0)], 120, vib=4.0)
    mix_into(x, lowpass(fl, 2200) * 0.32, 0.34, wrap=False)
    write_wav("kago", lowpass(fade_out(x, 0.7), 2600), 0.7)

    # starting a run: two quick gusts of wind, like a door to the mountain swinging open (his idea:
    # "a double tap kind of wind"), a soft drum under the second, then a bowl and a rising koto call
    # that ring on and invite you up the road
    sec = 3.4
    n = int(sec * SR)
    x = np.zeros(n)
    for at, ln, lo, hi, g in ((0.0, 0.3, 550, 2000, 1.0), (0.26, 0.45, 750, 2700, 1.1)):
        m = int(ln * SR)
        tt = t_of(ln)
        u = tt / ln
        shape = np.sin(np.pi * np.minimum(1, u * 1.6)) ** 1.4 * np.exp(-u * 1.5)   # swells fast, trails off
        gust = np.zeros(m)
        noise = rng.normal(0, 1, m)
        # sweep a narrow band upward through the gust so it whistles a little, like air through bamboo
        for k in range(6):
            seg = slice(k * m // 6, (k + 1) * m // 6)
            c = lo + (hi - lo) * (k + 0.5) / 6
            gust[seg] = highpass(lowpass(noise, c * 1.4), c * 0.6)[seg]
        gust = lowpass(gust, 3200) * shape
        mix_into(x, gust, at, g, wrap=False)
    mix_into(x, taiko(0.9, 100, 44, 0.9), 0.3, 0.22, wrap=False)
    mix_into(x, rin(hz(62), 2.5, d=1.5, soft=0.6), 0.6, 0.28, wrap=False)
    for k, m in enumerate([62, 69, 74, 79]):
        mix_into(x, pluck(hz(m), 1.8, 0.45), 0.66 + 0.13 * k, 0.24 + 0.04 * k, wrap=False)
    mix_into(x, drop(hz(86), 0.3), 1.2, 0.18, wrap=False)
    # and a breathy flute climbing up the scale after the wind, like the road up the mountain
    fl = flute([(62, 0.5), (67, 0.5), (69, 0.5), (74, 0.75), (79, 2.25)], 150)
    mix_into(x, fade_out(fl, 0.6), 0.5, 0.3, wrap=False)
    write_wav("start", lowpass(fade_out(x, 0.7), 4000), 0.75)

    # a page turning between realms: soft washi paper lifting and rolling, a few dry crinkles,
    # and a low breath of air as it goes. Its own seed, so the music stays exactly as it was.
    pr = np.random.default_rng(2401)
    sec = 1.2
    n = int(sec * SR)
    t = t_of(sec)
    shape = np.sin(np.pi * np.clip(t / sec, 0, 1)) ** 1.6
    hiss = highpass(lowpass(pr.normal(0, 1, n), 3800), 500) * shape * (0.6 + 0.4 * np.sin(2 * np.pi * 2.2 * t) ** 2)
    crink = np.zeros(n)
    for _ in range(26):
        at = int(pr.uniform(0.1, 0.95) * n)
        k = int(0.012 * SR)
        if at + k < n:
            crink[at:at + k] += lowpass(pr.normal(0, 1, k), 2600) * env(k, 0.0004, 0.004) * pr.uniform(0.2, 0.7)
    air = lowpass(pr.normal(0, 1, n), 260) * shape * 1.6
    x = hiss * 0.5 + crink * 0.45 + air * 0.5
    write_wav("peel", lowpass(fade_out(x, 0.3), 3200), 0.5)


# ---------------------------------------------------------------- music
# In scale (miyako-bushi) on D: D Eb G A Bb, a calm, old-fashioned sound
IN_D = [50, 51, 55, 57, 58]


def in_scale(lo, hi, base=IN_D):
    out = []
    for o in range(-2, 4):
        for m in base:
            v = m + 12 * o
            if lo <= v <= hi:
                out.append(v)
    return sorted(out)


def calm():
    """Travelling music for the menus and tabs: koto patterns, a flute line, a soft drone."""
    bpm = 72
    beat = 60 / bpm
    bars = 16
    L = bars * 4 * beat
    buf = np.zeros(int(L * SR))
    # drone: D and A, very soft, breathing
    t = np.arange(len(buf)) / SR
    per = lambda f: round(f * L) / L  # whole cycles per loop, so the loop point doesn't click
    drone = (np.sin(2 * np.pi * per(hz(38)) * t) + 0.6 * np.sin(2 * np.pi * per(hz(45)) * t)) * (0.55 + 0.45 * np.sin(2 * np.pi * t / L * 4) ** 2)
    buf += drone * 0.10
    # koto: a four-bar progression of broken patterns, played twice with small changes
    prog = [[50, 57, 62, 63], [48 + 3, 55, 58, 62], [46, 53 + 2, 58, 62], [45, 52 + 3, 57, 58]]
    pat = [0, 2, 1, 3, 2, 1, 3, 2]
    for bar in range(bars):
        ch = prog[bar % 4]
        for e in range(8):
            if bar % 4 == 3 and e >= 6:
                continue
            m = ch[pat[e]] + (12 if (bar >= 8 and e in (3, 6)) else 0)
            vel = (0.9 if e % 4 == 0 else 0.6) * (0.9 + 0.2 * rng.random())
            mix_into(buf, pluck(hz(m), 2.2, 0.45, 0.9965), (bar * 4 + e * 0.5) * beat + rng.normal(0, 0.006), 0.28 * vel)
    # flute melody: phrases of 2 bars, in the In scale
    notes_hi = in_scale(62, 79)
    phrases = [
        [(69, 1.5), (70, 0.5), (69, 1), (67, 1), (62, 3), (None, 1)],
        [(63, 1), (67, 1), (69, 2), (74, 1.5), (72 - 2 + 0, 0.5), (69, 2)],
        [(74, 2), (75, 1), (74, 1), (70, 1), (69, 1), (67, 2)],
        [(69, 1), (67, 0.5), (63, 0.5), (62, 4), (None, 2)],
    ]
    mel = []
    for rep in range(2):
        for ph in phrases:
            mel += [(m if m is None or m in notes_hi or m - 12 in notes_hi else m, b) for m, b in ph]
    fl = flute([(None, 4)] + mel, bpm)
    # the flute rests for the first bar, then plays the eight phrases; its last bar wraps round to the start
    mix_into(buf, fl, 0.0, 0.17)
    # wood block every other bar, very quiet
    for bar in range(0, bars, 2):
        mix_into(buf, rim(0.1), (bar * 4 + 3.5) * beat, 0.05)
    # gentle reverb: a few delayed, softened copies (wrapping so the loop is seamless)
    wet = np.zeros_like(buf)
    for d, g in ((0.11, 0.35), (0.23, 0.25), (0.37, 0.18), (0.53, 0.12)):
        wet += np.roll(lowpass(buf, 3000), int(d * SR)) * g
    return buf + wet


def battle():
    """Fight music: taiko patterns, a driving koto ostinato and shamisen stabs."""
    bpm = 132
    beat = 60 / bpm
    bars = 16
    L = bars * 4 * beat
    buf = np.zeros(int(L * SR))
    big = taiko(0.9, 100, 42, 1.4)
    mid = taiko(0.5, 160, 80, 0.8)
    for bar in range(bars):
        b0 = bar * 4
        for s16 in range(16):
            at = (b0 + s16 * 0.25) * beat
            if s16 in (0, 6, 10) or (bar % 4 == 3 and s16 in (12, 14)):
                mix_into(buf, big, at, 0.55)
            if s16 in (4, 12) or (bar % 2 and s16 == 14):
                mix_into(buf, mid, at, 0.35)
            if s16 % 2 == 1 and bar >= 4:
                mix_into(buf, rim(0.08), at, 0.08)
    # koto ostinato on D in-scale, two-bar pattern, moving down to C for bars 4 and 12
    ost = [50, 57, 58, 57, 62, 57, 58, 55]
    for bar in range(bars):
        shift = -2 if bar % 8 in (4, 5) else (1 if bar % 8 == 6 else 0)
        for e in range(8):
            m = ost[e] + shift
            mix_into(buf, pluck(hz(m), 0.6, 0.65, 0.993), (bar * 4 + e * 0.5) * beat, 0.22 * (1.0 if e % 2 == 0 else 0.7))
    # shamisen stabs: bright short plucks on the off beats of bars 8 to 15
    stab = [74, 75, 74, 70, 69, 70, 74, 79]
    for bar in range(8, bars):
        for k in (1.5, 3.5):
            m = stab[(bar * 2 + int(k)) % len(stab)]
            mix_into(buf, pluck(hz(m), 0.35, 0.95, 0.985), (bar * 4 + k) * beat, 0.22)
    # flute call over the second half
    call = [(74, 1), (75, 0.5), (74, 0.5), (70, 2), (None, 4), (69, 1), (70, 0.5), (69, 0.5), (62, 2), (None, 4),
            (74, 0.5), (79, 0.5), (75, 1), (74, 2), (None, 4), (70, 1), (69, 1), (62, 6)]
    fl = flute(call, bpm)
    mix_into(buf, fl, 16 * beat * 2, 0.13)
    wet = np.zeros_like(buf)
    for d, g in ((0.09, 0.25), (0.19, 0.15)):
        wet += np.roll(lowpass(buf, 2500), int(d * SR)) * g
    return buf + wet


def main():
    global rng
    os.makedirs(OUT, exist_ok=True)
    effects()
    # the music gets its own seed, so changing an effect never changes the music's tiny timing touches
    rng = np.random.default_rng(1601)
    # music stays WAV so the loop point is sample-exact; Godot packs it small with QOA (see the .import files)
    write_wav("music_calm", calm(), 0.7)
    write_wav("music_battle", battle(), 0.75)
    for f in sorted(os.listdir(OUT)):
        if f.endswith((".wav", ".ogg")):
            print("%-18s %7.1f KB" % (f, os.path.getsize(os.path.join(OUT, f)) / 1024))


if __name__ == "__main__":
    main()
