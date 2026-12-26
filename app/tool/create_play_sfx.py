"""Original procedural sounds for Bomber, football, scratch cards and streaks.

Shares the synthesis of create_pack_sfx.py without writing its files again.
"""
from pathlib import Path
import random

source = (Path(__file__).with_name('create_pack_sfx.py')).read_text(encoding='utf8')
exec(source.split('# --- wrappers')[0])
rng = random.Random(2612)

# --- Bomber -----------------------------------------------------------------
drop = blank(.3)
put(drop, tone(.16, lambda k: 240 - 120 * k, fall(6), ((1, 1), (2, .3))), 0)
put(drop, tone(.09, lambda k: 900 - 200 * k, fall(8)), .1, .25)
save('bomber_drop.wav', drop, .7)

blast = blank(.85)
put(blast, tone(.7, lambda k: 42 + 130 * math.exp(-k * 9), fall(4), ((1, 1), (2, .3))), 0, 1)
put(blast, noise(.6, flat(70), lambda k: 3200 * math.exp(-k * 4) + 180, fall(5)), 0, 1)
put(blast, crackle(.4, 26, 900, 4000), .1, .3)
save('bomber_blast.wav', blast)

power = blank(.6)
for i, f in enumerate([523.25, 659.25, 783.99, 1046.5]):
    put(power, bell(f, .4, 7), i * .06, .5)
save('bomber_power.wav', power, .7)

hit = blank(.5)
put(hit, tone(.4, lambda k: 620 * math.exp(-k * 1.6) + 40 * math.sin(k * 60), fall(3), ((1, 1), (2, .4))), 0, .8)
put(hit, noise(.1, flat(300), flat(3000), fall(5)), 0, .6)
save('bomber_hit.wav', hit, .7)

# --- football ---------------------------------------------------------------
kick = blank(.32)
put(kick, tone(.2, lambda k: 165 - 95 * k, fall(6), ((1, 1), (2, .25))), 0, 1)
put(kick, noise(.05, flat(400), flat(3500), fall(5)), 0, .7)
save('football_kick.wav', kick)

post = blank(.9)
put(post, tone(.85, flat(612), fall(6), ((1, 1), (2.32, .6), (4.1, .3), (5.9, .15))), 0, .8)
put(post, noise(.03, flat(800), flat(7000), fall(4)), 0, .7)
save('football_post.wav', post, .7)

goal = blank(1.5)
put(goal, noise(1.4, lambda k: 350 + 200 * math.sin(math.pi * k), lambda k: 1500 + 1400 * math.sin(math.pi * k), lambda k: math.sin(math.pi * min(1, k * 1.2)) ** .7 * (.75 + .25 * math.sin(k * 70))), 0, .55)
for i, f in enumerate([392, 523.25, 659.25, 783.99]):
    put(goal, bell(f, .8, 5), .04 + i * .09, .5)
save('football_goal.wav', goal, .75)

catch = blank(.35)
put(catch, tone(.12, lambda k: 130 - 40 * k, fall(5)), 0, .8)
put(catch, noise(.14, flat(250), flat(2200), fall(5)), 0, .8)
put(catch, noise(.08, flat(300), flat(1800), fall(5)), .13, .5)
save('football_save.wav', catch, .7)

# --- shared -----------------------------------------------------------------
scratch = blank(.34)
for i in range(3):
    put(scratch, noise(.1, lambda k: 1800 + 900 * k, lambda k: 6000 + 1500 * k, lambda k: math.sin(math.pi * k)), i * .1, 1 - i * .15)
save('scratch.wav', scratch, .6)

error = blank(.34)
put(error, tone(.13, flat(277.18), fall(4), ((1, 1), (2, .3))), 0, .8)
put(error, tone(.17, flat(220), fall(4), ((1, 1), (2, .3))), .14, .8)
save('error.wav', error, .55)

combo = blank(.9)
for i, f in enumerate([523.25, 659.25, 783.99, 1046.5, 1318.5]):
    put(combo, bell(f, .6, 6), i * .07, .5)
put(combo, noise(.5, lambda k: 2500 + 2500 * k, lambda k: 6000 + 3500 * k, lambda k: math.sin(math.pi * k) ** 2), .15, .2)
save('combo.wav', combo, .75)

for pattern in ('bomber_*', 'football_*', 'scratch', 'error', 'combo'):
    for path in sorted(ROOT.glob(pattern + '.wav')):
        with wave.open(str(path)) as w:
            seconds = w.getnframes() / RATE
        print(f'{path.name:22} {seconds:4.2f}s {path.stat().st_size // 1024} KB')
