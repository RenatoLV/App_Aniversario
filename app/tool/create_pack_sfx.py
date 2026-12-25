"""Original procedural sounds for opening card packs (no dependencies, no samples)."""
from pathlib import Path
import math
import random
import struct
import wave

ROOT = Path(__file__).resolve().parents[1] / 'assets' / 'audio'
RATE = 22050
TAU = math.tau
rng = random.Random(1225)


def save(name, values, peak=.8):
    top = max(abs(v) for v in values) or 1
    # Soft saturation keeps the body of the sound without clipping.
    values = [math.tanh(1.5 * v / top) / math.tanh(1.5) for v in values]
    data = bytearray()
    n = len(values)
    for i, value in enumerate(values):
        fade = min(1, i / 60, (n - i - 1) / 900)
        data.extend(struct.pack('<h', round(value * peak * fade * 32767)))
    with wave.open(str(ROOT / name), 'wb') as out:
        out.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        out.writeframes(data)


def blank(seconds):
    return [0.0] * round(seconds * RATE)


def noise(seconds, low, high, envelope):
    """Noise between two moving cut-offs; each argument is a function of 0..1."""
    n = round(seconds * RATE)
    out, a, b = [], 0.0, 0.0
    for i in range(n):
        k = i / n
        white = rng.uniform(-1, 1)
        fa = 1 - math.exp(-TAU * high(k) / RATE)
        fb = 1 - math.exp(-TAU * low(k) / RATE)
        a += (white - a) * fa
        b += (a - b) * fb
        out.append((a - b) * envelope(k))
    return out


def tone(seconds, freq, envelope, partials=((1, 1),)):
    n = round(seconds * RATE)
    out, phase = [], 0.0
    for i in range(n):
        k = i / n
        phase += freq(k) / RATE
        out.append(envelope(k) * sum(g * math.sin(TAU * phase * p) for p, g in partials))
    return out


def put(target, source, at, gain=1.0):
    start = round(at * RATE)
    for i, value in enumerate(source):
        if start + i >= len(target):
            break
        target[start + i] += value * gain


def echo(values, delay, gain, repeats=3):
    out = values[:]
    step = round(delay * RATE)
    for r in range(1, repeats + 1):
        g = gain ** r
        for i in range(step * r, len(values)):
            out[i] += values[i - step * r] * g
    return out


def flat(v):
    return lambda k: v


def fall(rate):
    return lambda k: math.exp(-k * rate)


def swell(power=2):
    return lambda k: k ** power * min(1, (1 - k) * 12)


def bell(freq, seconds=1.6, decay=5):
    return tone(seconds, flat(freq), fall(decay), ((1, 1), (2.01, .35), (2.76, .22), (5.4, .07)))


def crackle(seconds, count, low=1500, high=8000):
    """Foil: many tiny clicks of different brightness."""
    out = blank(seconds)
    for _ in range(count):
        d = rng.uniform(.004, .02)
        put(out, noise(d, flat(low), flat(rng.uniform(low * 2, high)), fall(5)),
            rng.uniform(0, seconds - d), rng.uniform(.2, 1))
    return out


def boom(seconds=1.4, start=110, end=34):
    out = tone(seconds, lambda k: end + (start - end) * math.exp(-k * 9), fall(4), ((1, 1), (2, .25)))
    put(out, noise(.25, flat(60), flat(1400), fall(6)), 0, .7)
    return out


def chord(freqs, seconds, step=0.0, decay=4):
    out = blank(seconds)
    for i, f in enumerate(freqs):
        put(out, bell(f, min(1.8, seconds), decay), i * step, .5)
    return out


# --- wrappers ---------------------------------------------------------------
save('pack_crinkle.wav', crackle(.42, 70), .6)

rip = blank(.72)
put(rip, noise(.5, lambda k: 700 + 1500 * k, lambda k: 3500 + 5000 * k, lambda k: math.sin(math.pi * k) ** .6 * (.55 + .45 * math.sin(k * 190) ** 2)), 0)
put(rip, crackle(.55, 90, 2200), .05, .6)
put(rip, noise(.12, flat(400), flat(5000), fall(5)), .5, .8)
save('pack_tear.wav', rip)

claw = blank(.62)
for i in range(3):
    put(claw, noise(.17, lambda k: 1200 + 2600 * k, lambda k: 5200 + 3500 * k, lambda k: math.sin(math.pi * k) ** 2), i * .055, 1 - i * .15)
put(claw, tone(.3, lambda k: 2600 - 900 * k, fall(7)), .1, .12)
put(claw, crackle(.35, 45), .22, .5)
save('pack_claw.wav', claw)

pop = blank(.6)
put(pop, tone(.16, lambda k: 190 + 520 * k, fall(6)), 0, 1)
put(pop, noise(.07, flat(500), flat(7000), fall(5)), 0, .9)
put(pop, crackle(.45, 60, 1800), .06, .45)
save('pack_pop.wav', pop)

shake = blank(1.0)
for i in range(9):
    at = .02 + .92 * (i / 9) ** .82
    put(shake, crackle(.09, 20), at, .5 + i * .06)
    put(shake, noise(.06, flat(180), flat(900), fall(4)), at, .6)
save('pack_shake.wav', shake, .7)

save('pack_whoosh.wav', noise(.48, lambda k: 250 + 900 * math.sin(math.pi * k), lambda k: 900 + 4200 * math.sin(math.pi * k), lambda k: math.sin(math.pi * k) ** 2), .7)

riffle = blank(1.35)
for i in range(10):
    at = i * .085
    put(riffle, noise(.075, flat(900), flat(6500), fall(4)), at, .8)
    put(riffle, crackle(.07, 12), at + .01, .4)
    put(riffle, bell(523.25 * 2 ** ([0, 2, 4, 7, 9, 12, 14, 16, 19, 21][i] / 12), .5, 8), at, .22)
save('pack_riffle.wav', riffle)

# Something special is among the ten: two heartbeats and a held note.
omen = blank(2.2)
for at in (.0, .24, .85, 1.09):
    put(omen, tone(.24, lambda k: 78 - 30 * k, fall(5), ((1, 1), (2, .3))), at, 1)
put(omen, tone(2.1, lambda k: 220 + 220 * k * k, swell(1.6), ((1, 1), (1.5, .5), (2, .3))), 0, .34)
put(omen, noise(1.2, lambda k: 1500 + 2500 * k, lambda k: 4000 + 5000 * k, swell(2)), .95, .35)
save('pack_omen.wav', omen)

# --- celestial --------------------------------------------------------------
rise = blank(3.9)
put(rise, tone(3.9, lambda k: 48 + 16 * k, lambda k: (.35 + .65 * k) * min(1, k * 8) * min(1, (1 - k) * 20), ((1, 1), (1.5, .5), (2.01, .4))), 0, .8)
put(rise, tone(3.9, lambda k: 110 * 2 ** (2 * k * k), swell(2), ((1, .7), (1.006, .7), (2, .3))), 0, .4)
put(rise, noise(3.9, lambda k: 300 + 2600 * k * k, lambda k: 900 + 7000 * k * k, swell(2.4)), 0, .6)
at, gap = .15, .82
while at < 3.6:
    put(rise, tone(.22, lambda k: 82 - 32 * k, fall(5)), at, .9)
    put(rise, tone(.2, lambda k: 70 - 28 * k, fall(6)), at + gap * .24, .6)
    at += gap
    gap = max(.26, gap * .82)
save('celestial_rise.wav', rise)

eclipse = blank(2.6)
put(eclipse, boom(1.6), 0, 1)
put(eclipse, tone(2.5, flat(98), lambda k: math.exp(-k * 2.6), ((1, 1), (1.498, .7), (2, .5), (2.52, .35), (4, .12))), .02, .55)
put(eclipse, chord([783.99, 987.77, 1174.66, 1567.98], 2.2, .09), .3, .5)
save('celestial_eclipse.wav', echo(eclipse, .17, .35))

comet = blank(2.6)
put(comet, noise(.3, lambda k: 3000 - 2600 * k, lambda k: 9000 - 6500 * k, lambda k: k), 0, .8)
put(comet, boom(1.5, 150, 30), .26, 1.2)
put(comet, noise(1.6, flat(60), lambda k: 1900 * math.exp(-k * 3) + 120, fall(4)), .27, .9)
put(comet, chord([1046.5, 1318.5, 1567.98, 2093, 2637], 1.9, .055, 6), .55, .42)
save('celestial_comet.wav', comet)

cat = blank(2.6)
put(cat, tone(.75, lambda k: 420 + 380 * math.sin(math.pi * min(1, k * 1.15)), lambda k: math.sin(math.pi * k) ** .7, ((1, 1), (2, .65), (3, .42), (4, .2), (5, .1))), 0, .6)
put(cat, boom(1.3, 120, 40), .5, .9)
put(cat, chord([659.25, 830.61, 987.77, 1318.5, 1661.2], 2.0, .08), .6, .55)
put(cat, [v * (.5 + .5 * math.sin(i / RATE * TAU * 25)) for i, v in enumerate(noise(1.4, flat(60), flat(420), lambda k: math.sin(math.pi * k)))], 1.1, .5)
save('celestial_cat.wav', echo(cat, .14, .3))

portal = blank(2.6)
put(portal, tone(.42, lambda k: 900 * math.exp(-k * 3.6) + 40, lambda k: k * min(1, (1 - k) * 15), ((1, 1), (1.02, .8))), 0, .7)
put(portal, boom(1.7, 95, 28), .4, 1.2)
put(portal, tone(1.9, lambda k: 146.83 + 5 * math.sin(k * 40), fall(3), ((1, 1), (2.02, .6), (3.03, .4), (5.1, .2))), .42, .5)
put(portal, chord([587.33, 739.99, 880, 1108.73], 1.8, .1), .7, .5)
save('celestial_portal.wav', echo(portal, .21, .4))

gate = blank(2.8)
put(gate, noise(.55, flat(70), lambda k: 340 + 260 * abs(math.sin(k * 30)), lambda k: math.sin(math.pi * k)), 0, .9)
put(gate, boom(1.2, 90, 36), .45, .9)
for i, f in enumerate([261.63, 329.63, 392, 523.25]):
    put(gate, tone(2.1, flat(f), lambda k: min(1, k * 14) * math.exp(-k * 2.2), ((1, 1), (2, .5), (3, .34), (4, .18), (5, .1))), .5 + i * .07, .34)
put(gate, chord([1046.5, 1318.5, 1567.98, 2093], 1.6, .1), .95, .4)
save('celestial_gate.wav', echo(gate, .19, .3))

for path in sorted(ROOT.glob('pack_*.wav')) + sorted(ROOT.glob('celestial_*.wav')):
    with wave.open(str(path)) as w:
        raw = struct.unpack(f'<{w.getnframes()}h', w.readframes(w.getnframes()))
    rms = math.sqrt(sum(v * v for v in raw) / len(raw)) / 32767
    print(f'{path.name:24} {len(raw) / RATE:4.2f}s peak={max(map(abs, raw)) / 32767:.2f} rms={rms:.3f} {path.stat().st_size // 1024} KB')
