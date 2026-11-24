"""Genera los sonidos de MoodyDo (synthwave suave y etéreo) en assets/sounds.

Es el mismo sintetizador de la propuesta de diseño: notas con envolvente,
un filtro paso bajo y un eco con realimentación. Uso: python tool/make_sounds.py
"""
import os
import wave

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'sounds')


def midi(m):
    return 440 * 2 ** ((m - 69) / 12)


def osc(kind, freq, n):
    t = np.arange(n) / RATE
    phase = (freq * t) % 1
    if kind == 'sine':
        return np.sin(2 * np.pi * freq * t)
    if kind == 'triangle':
        return 4 * np.abs(phase - .5) - 1
    if kind == 'sawtooth':
        return 2 * phase - 1
    raise ValueError(kind)


def tone(buf, m, start, dur, kind='triangle', gain=.12, attack=.015, det=0):
    dets = [-det, 0, det] if det else [0]
    s = int(start * RATE)
    n = int((dur + .05) * RATE)
    if s + n > len(buf):
        n = len(buf) - s
    t = np.arange(n) / RATE
    env = np.where(
        t < attack,
        1e-4 * (gain / 1e-4) ** np.minimum(t / attack, 1),
        gain * (1e-4 / gain) ** np.clip((t - attack) / max(dur - attack, 1e-3), 0, 1),
    )
    for d in dets:
        f = midi(m) * 2 ** (d / 1200)
        buf[s:s + n] += osc(kind, f, n) * env / len(dets)


def finish(dry, name, cutoff=3400):
    # Paso bajo de un polo.
    a = np.exp(-2 * np.pi * cutoff / RATE)
    lp = np.zeros_like(dry)
    y = 0.0
    for i, x in enumerate(dry):
        y = (1 - a) * x + a * y
        lp[i] = y
    # Eco con realimentación.
    d = int(.27 * RATE)
    echo = np.zeros_like(lp)
    for i in range(d, len(lp)):
        echo[i] = lp[i - d] + .38 * echo[i - d]
    out = lp + .45 * echo
    # Final suave y normalización.
    fade = int(.25 * RATE)
    out[-fade:] *= np.linspace(1, 0, fade)
    out = out / max(1e-6, np.max(np.abs(out))) * .8
    data = (out * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())
    print(name, f'{len(out) / RATE:.1f} s')


def buffer(seconds):
    return np.zeros(int(seconds * RATE))


def crear():
    b = buffer(2.0)
    tone(b, 76, 0, .55, 'sine', .16)
    tone(b, 83, .09, .95, 'sine', .14)
    tone(b, 95, .09, .7, 'sine', .035)
    finish(b, 'confirm.wav')


def completar():
    b = buffer(2.6)
    for i, m in enumerate([72, 76, 79, 83, 88]):
        tone(b, m, i * .07, 1.3 - i * .1, 'triangle', .11)
    for m in [60, 67, 71, 76]:
        tone(b, m, .12, 1.5, 'sawtooth', .035, .2, 8)
    tone(b, 91, .4, .9, 'sine', .045)
    finish(b, 'complete.wav')


def racha():
    b = buffer(6.0)
    for i, m in enumerate([48, 55, 60, 64, 67, 71]):
        tone(b, m, i * .22, 4.6 - i * .22, 'sawtooth', .05, 1.1, 10)
    for i, m in enumerate([72, 76, 79, 83, 84, 88, 91, 95]):
        tone(b, m, .5 + i * .2, 1.6, 'triangle', .075, .02)
    for i, m in enumerate([96, 100, 103]):
        tone(b, m, 2.2 + i * .25, 1.8, 'sine', .045)
    tone(b, 74, 2.4, 2.4, 'sawtooth', .04, .8, 12)
    finish(b, 'streak.wav')


def listo():
    b = buffer(3.0)
    for m in [67, 71, 74, 78]:
        tone(b, m, 0, 1.9, 'sawtooth', .05, .25, 7)
    tone(b, 86, .2, 1.2, 'sine', .07)
    finish(b, 'accept.wav')


def aviso():
    b = buffer(2.0)
    tone(b, 81, 0, .6, 'sine', .15)
    tone(b, 76, .18, .95, 'sine', .14)
    finish(b, 'notice.wav')


def burbuja():
    # Un «puf»: un tono corto que sube de golpe y se apaga.
    b = buffer(.9)
    n = int(.11 * RATE)
    t = np.arange(n) / RATE
    f = 320 * 2 ** (t / .11 * 1.7)
    b[:n] += np.sin(2 * np.pi * np.cumsum(f) / RATE) * .2 * np.minimum(t / .006, 1) * np.exp(-t * 22)
    tone(b, 88, .05, .22, 'sine', .035)
    finish(b, 'pop.wav', 4200)


def reabrir():
    b = buffer(1.8)
    for i, m in enumerate([79, 76, 72]):
        tone(b, m, i * .09, .8 - i * .1, 'triangle', .1)
    tone(b, 67, .22, .9, 'sine', .06)
    finish(b, 'reopen.wav')


def deslizar(name, de, a, dur=.78):
    """Un tono que se desliza de una nota a otra, con pasos que se oyen."""
    b = buffer(dur + .9)
    n = int(dur * RATE)
    x = np.arange(n) / n
    ease = np.where(x < .5, 4 * x ** 3, 1 - (2 - 2 * x) ** 3 / 2)
    f = midi(de) * 2 ** ((a - de) / 12 * ease)
    env = np.minimum(x / .03, 1) * np.minimum((1 - x) / .12, 1)
    ph = np.cumsum(f) / RATE
    b[:n] += (np.sin(2 * np.pi * ph) * .11 + np.sin(4 * np.pi * ph) * .03) * env
    for k in range(7):
        m = de + (a - de) * k / 6
        tone(b, m + 12, dur * k / 6 * .95, .16, 'sine', .045)
    tone(b, a, dur * .95, .5, 'triangle', .08)
    finish(b, name, 4200)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    crear()
    completar()
    racha()
    listo()
    aviso()
    burbuja()
    reabrir()
    deslizar('energy_down.wav', 81, 64)
    deslizar('energy_up.wav', 64, 81)
