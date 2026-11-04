# Qué hace: genera los sonidos originales de la app como WAV en assets/sounds.
# Uso: python tool/generate_sounds.py
# Notas: son tonos sintetizados aquí mismo, sin material de terceros. Solo usa la
#   biblioteca estándar de Python.
import math
import os
import struct
import wave

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'sounds')


def tone(freq, start, length, volume=0.5):
    """Nota con ataque corto y caída suave, más un armónico que le da brillo."""
    return (freq, start, length, volume)


def render(notes, total):
    samples = [0.0] * int(RATE * total)
    for freq, start, length, volume in notes:
        first = int(RATE * start)
        for i in range(int(RATE * length)):
            if first + i >= len(samples):
                break
            t = i / RATE
            attack = min(1.0, t / 0.006)
            decay = math.exp(-5.0 * t / length)
            wave_value = math.sin(2 * math.pi * freq * t) + 0.25 * math.sin(4 * math.pi * freq * t)
            samples[first + i] += wave_value * attack * decay * volume
    peak = max(abs(s) for s in samples) or 1
    return [s / peak * 0.8 for s in samples]


def save(name, samples):
    path = os.path.join(OUT, name)
    with wave.open(path, 'wb') as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(b''.join(struct.pack('<h', int(s * 32767)) for s in samples))
    print(path, f'{len(samples) / RATE:.2f} s')


os.makedirs(OUT, exist_ok=True)
# Completar: arpegio ascendente, alegre.
save('complete.wav', render([tone(659.25, 0, .16), tone(830.61, .08, .16), tone(987.77, .16, .32)], .5))
# Confirmar una planificación: dos notas firmes.
save('confirm.wav', render([tone(523.25, 0, .14), tone(783.99, .09, .28)], .38))
# Aceptar una recomendación: subida breve.
save('accept.wav', render([tone(698.46, 0, .1), tone(880.0, .06, .2)], .27))
# Aviso: una nota suave.
save('notice.wav', render([tone(587.33, 0, .3, .4)], .32))
