#!/usr/bin/env python3
"""Synthesizes the bundled alarm tones into App/Sounds. Run from the repo root."""
import array, math, subprocess, tempfile, wave

RATE, SECONDS = 44100, 29
TOTAL = RATE * SECONDS


def note(freq, length, partials, decay):
    """A struck tone: (ratio, level) partials under an exponential decay."""
    out = []
    for i in range(int(RATE * length)):
        t = i / RATE
        env = min(1, t / 0.004) * math.exp(-decay * t) * min(1, (length - t) / 0.02)
        out.append(env * sum(a * math.sin(2 * math.pi * freq * r * t) for r, a in partials))
    return out


def sequence(events, loop, partials, decay, length, swell=False):
    """Loops (time, frequency) events; swell fades in over the first 20 seconds."""
    buf = array.array("d", bytes(8 * TOTAL))
    cache = {f: note(f, length, partials, decay) for _, f in events}
    for n in range(math.ceil(SECONDS / loop)):
        for at, f in events:
            start = int((n * loop + at) * RATE)
            for i, v in enumerate(cache[f]):
                if start + i >= TOTAL:
                    break
                buf[start + i] += v
    if swell:
        for i in range(TOTAL):
            buf[i] *= min(1, 0.15 + 0.85 * i / (20 * RATE))
    return buf


def siren():
    buf, phase = array.array("d", bytes(8 * TOTAL)), 0.0
    for i in range(TOTAL):
        phase += 2 * math.pi * (950 + 350 * math.sin(2 * math.pi * i / RATE)) / RATE
        buf[i] = math.sin(phase) + 0.3 * math.sin(3 * phase)
    return buf


def save(name, buf):
    peak = max(map(abs, buf)) or 1
    with tempfile.NamedTemporaryFile(suffix=".wav") as tmp:
        with wave.open(tmp.name, "wb") as w:
            w.setnchannels(1), w.setsampwidth(2), w.setframerate(RATE)
            w.writeframes(array.array("h", (int(v / peak * 30000) for v in buf)).tobytes())
        subprocess.run(["afconvert", "-f", "caff", "-d", "ima4", tmp.name, f"App/Sounds/{name}.caf"], check=True)


C, D, E, G, A, C2, E2 = 523.25, 587.33, 659.25, 783.99, 880, 1046.5, 1318.5
save("wood", sequence([(0, C), (.2, E), (.4, G), (.6, C2), (1, G), (1.2, C2)], 2, [(1, 1), (3.9, .25), (9.2, .06)], 7, .8))
save("bell", sequence([(0, G), (1, E)], 2.5, [(.5, .5), (1, 1), (1.19, .5), (2, .5), (2.74, .3), (4.1, .15)], 1.8, 2.4))
save("digital", sequence([(0, 2000), (.13, 2000), (.26, 2000), (.39, 2000)], 1, [(1, 1), (3, .3)], 0, .08))
save("sunrise", sequence([(0, C / 2), (.5, G / 2), (1, C), (1.5, E), (2, G), (2.5, D), (3, A), (3.5, E)], 4, [(1, 1), (2, .3), (3, .1)], 1.2, 2, swell=True))
save("musicbox", sequence([(0, E2), (.25, C2), (.5, G), (.75, C2), (1, E2), (1.25, C2), (1.5, A), (1.75, G)], 2, [(1, 1), (2, .4), (5.4, .12)], 4, 1.2))
save("siren", siren())
save("silence", array.array("d", bytes(8 * TOTAL)))
