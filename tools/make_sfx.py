#!/usr/bin/env python3
"""Erzeugt die Soundeffekte von Regale als WAV (44,1 kHz, 16 Bit, mono) in mod/Regale/sfx/.

Alles synthetisch, keine fremden Samples. Klangidee: dunkel und trocken wie ein Sport-Broadcast,
tiefe Schläge, gefiltertes Rauschen, gedämpfte Akkorde, etwas Hall; keine hellen Pieptöne.
Aufruf aus dem Projektordner: python3 tools/make_sfx.py   (braucht numpy)
"""
import os
import wave

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "mod", "CouchContest", "sfx")
rng = np.random.default_rng(11)


def n_of(seconds):
    return int(RATE * seconds)


def t_axis(seconds):
    return np.arange(n_of(seconds)) / RATE


def env(n, attack=0.005, decay=0.2):
    t = np.arange(n) / RATE
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    return a * np.exp(-t / max(decay, 1e-4))


def lowpass(x, cutoff, passes=2):
    a = np.exp(-2 * np.pi * cutoff / RATE)
    y = x
    for _ in range(passes):
        out = np.empty_like(y)
        acc = 0.0
        for i, v in enumerate(y):
            acc = (1 - a) * v + a * acc
            out[i] = acc
        y = out
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff, passes=1)


def sweep(f0, f1, seconds, curve=1.0):
    t = t_axis(seconds)
    k = (t / seconds) ** curve
    f = f0 * (f1 / f0) ** k
    return np.sin(2 * np.pi * np.cumsum(f) / RATE)


def saw(freq, seconds, detune=0.0):
    t = t_axis(seconds)
    s = 2 * ((t * freq) % 1) - 1
    if detune:
        s = 0.5 * s + 0.5 * (2 * ((t * freq * (1 + detune)) % 1) - 1)
    return s


def noise(seconds):
    return rng.uniform(-1, 1, n_of(seconds))


def sat(x, drive=1.5):
    return np.tanh(x * drive) / np.tanh(drive)


def reverb(x, seconds=1.2, mix=0.25, tone=3500):
    """Hall über Faltung mit abklingendem, gefiltertem Rauschen."""
    ir = lowpass(noise(seconds), tone, passes=1) * np.exp(-np.arange(n_of(seconds)) / RATE / (seconds / 5))
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    size = len(x) + len(ir)
    wet = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[: len(x) + len(ir) - 1]
    dry = np.concatenate([x, np.zeros(len(wet) - len(x))])
    return dry * (1 - mix) + wet * mix * 3


def place(buf, sig, at):
    i = n_of(at)
    end = min(len(buf), i + len(sig))
    buf[i:end] += sig[: end - i]


def write(name, x, peak=0.8):
    x = x - np.mean(x)
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    fade = n_of(0.03)
    x[-fade:] *= np.linspace(1, 0, fade)
    data = (x * 32767).astype("<i2").tobytes()
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)
    print(f"{name}: {len(x) / RATE:.2f} s")


def kick(freq0=95, freq1=42, seconds=0.5, decay=0.18):
    return sweep(freq0, freq1, seconds, 0.35) * env(n_of(seconds), 0.002, decay)


def chord(freqs, seconds, cutoff, attack, decay, detune=0.004):
    s = np.zeros(n_of(seconds))
    for f in freqs:
        s += saw(f, seconds, detune)
    s = lowpass(s / len(freqs), cutoff)
    return s * env(len(s), attack, decay)


def go():
    # tiefer, trockener Schlag mit kurzem Luftzug davor
    buf = np.zeros(n_of(0.9))
    air = highpass(lowpass(noise(0.18), 5000), 900) * np.linspace(0, 1, n_of(0.18)) ** 3 * 0.35
    place(buf, air, 0.0)
    place(buf, sat(kick(110, 45, 0.6, 0.2), 2.0), 0.17)
    snap = highpass(noise(0.05), 1500) * env(n_of(0.05), 0.001, 0.012) * 0.4
    place(buf, snap, 0.17)
    write("go.wav", reverb(buf, 0.8, 0.18)[: n_of(1.2)])


def bail():
    # dumpfer Aufprall: Sub-Abfall, gedämpftes Knirschen, dunkler Nachhall
    buf = np.zeros(n_of(1.1))
    place(buf, sat(kick(80, 30, 0.8, 0.3), 2.5), 0.0)
    crunch = lowpass(noise(0.3), 900) * env(n_of(0.3), 0.001, 0.07) * 0.8
    place(buf, crunch, 0.0)
    rumble = lowpass(noise(0.9), 220) * env(n_of(0.9), 0.02, 0.35) * 0.9
    place(buf, rumble, 0.03)
    write("bail.wav", reverb(buf, 1.4, 0.22, 1800)[: n_of(1.6)])


def timeup():
    # gedämpftes tiefes Signal: zwei weiche Pulse aus gefilterten Sägezähnen
    buf = np.zeros(n_of(1.4))
    for at, f in ((0.0, 98.0), (0.32, 73.4)):
        s = lowpass(saw(f, 0.5, 0.01), 600) * env(n_of(0.5), 0.01, 0.25)
        s += 0.5 * np.sin(2 * np.pi * f / 2 * t_axis(0.5)) * env(n_of(0.5), 0.01, 0.3)
        place(buf, sat(s, 1.8), at)
    write("timeup.wav", reverb(buf, 1.2, 0.2, 2000)[: n_of(1.8)])


def tick():
    # leises Holz-Klicken, tief statt piepsig
    s = np.sin(2 * np.pi * 620 * t_axis(0.06)) * env(n_of(0.06), 0.0005, 0.012)
    s += lowpass(noise(0.06), 3000) * env(n_of(0.06), 0.0005, 0.004) * 0.5
    write("tick.wav", s, peak=0.55)


def ready():
    # gedämpfter Moll-Septakkord, kurz angeschlagen
    s = chord((110.0, 164.8, 196.0, 261.6), 0.7, 900, 0.004, 0.18)
    write("ready.wav", reverb(s, 1.0, 0.25, 2500)[: n_of(1.2)], peak=0.65)


def best():
    # Luft, die aufgeht: gefiltertes Rauschen schwillt an, darunter eine weiche Quinte
    buf = np.zeros(n_of(1.0))
    rise = highpass(lowpass(noise(0.45), 7000), 1200) * np.linspace(0, 1, n_of(0.45)) ** 2 * 0.3
    place(buf, rise, 0.0)
    pad = chord((220.0, 329.6, 440.0), 0.8, 1800, 0.02, 0.3)
    place(buf, pad, 0.4)
    write("best.wav", reverb(buf, 1.2, 0.28, 4000)[: n_of(1.6)], peak=0.65)


def win():
    # tiefer Schlag, dann ein warmer, breiter Dur-9-Akkord, der langsam aufgeht und ausklingt
    buf = np.zeros(n_of(3.6))
    place(buf, sat(kick(90, 38, 0.9, 0.35), 2.2), 0.0)
    pad = chord((73.4, 110.0, 146.8, 185.0, 220.0, 329.6), 3.4, 1400, 0.35, 1.3, detune=0.006)
    place(buf, lowpass(pad, 2200, passes=1) * 1.2, 0.05)
    shimmer = highpass(lowpass(noise(2.4), 9000), 3000) * env(n_of(2.4), 0.6, 0.8) * 0.08
    place(buf, shimmer, 0.3)
    write("win.wav", reverb(buf, 2.2, 0.3, 3000)[: n_of(4.5)], peak=0.8)


def spot():
    # Spot steht: kurzer, trockener Schlag und eine einrastende Quarte, die schnell abklingt
    buf = np.zeros(n_of(0.8))
    place(buf, sat(kick(120, 60, 0.3, 0.08), 1.8) * 0.8, 0.0)
    click = highpass(noise(0.02), 2500) * env(n_of(0.02), 0.0005, 0.005) * 0.35
    place(buf, click, 0.0)
    place(buf, chord((146.8, 196.0), 0.35, 1400, 0.003, 0.09), 0.06)
    place(buf, chord((196.0, 261.6), 0.45, 1600, 0.003, 0.12), 0.16)
    write("spot.wav", reverb(buf, 0.9, 0.2, 3000)[: n_of(1.1)], peak=0.65)


def round_won():
    # Runde gewonnen: tiefer Schlag, dann zwei warme Akkorde (Moll nach Dur), kürzer als der Sieg
    buf = np.zeros(n_of(1.9))
    place(buf, sat(kick(95, 40, 0.6, 0.22), 2.0), 0.0)
    place(buf, chord((110.0, 130.8, 164.8, 220.0), 0.6, 1200, 0.01, 0.25), 0.04)
    place(buf, chord((98.0, 146.8, 196.0, 246.9), 1.3, 1500, 0.05, 0.6, detune=0.006), 0.42)
    write("round.wav", reverb(buf, 1.6, 0.28, 3000)[: n_of(2.6)], peak=0.75)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    go()
    bail()
    timeup()
    tick()
    ready()
    best()
    win()
    spot()
    round_won()
