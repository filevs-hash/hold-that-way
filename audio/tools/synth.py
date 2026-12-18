"""The score and noise synthesis are entirely procedural, no sample packs."""
from pathlib import Path
import subprocess
import numpy as np
from scipy import signal

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / ".toolchain"
CACHE.mkdir(exist_ok=True)
(CACHE / ".gdignore").touch()
RATE = 22050
RNG = np.random.default_rng(85573)
TAU = np.pi * 2


def save(name, y, quality=3):
    peak = np.max(np.abs(y))
    assert np.isfinite(peak) and peak > 0
    encoded = np.array(y * (0.84 / peak), dtype="<f4")
    subprocess.run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-f", "f32le",
                    "-ar", str(RATE), "-ac", "1", "-i", "-", "-c:a", "libvorbis",
                    "-q:a", str(quality), str(CACHE / (name + ".ogg"))],
                   check=True, input=encoded.tobytes())
    print(name, round(len(y) / RATE, 3), "s")


def time(duration):
    return np.arange(round(RATE * duration)) / RATE


def add(dst, offset, src, amp=1):
    index = round(offset * RATE)
    length = min(len(dst) - index, len(src))
    if length > 0:
        dst[index:index+length] += src[:length] * amp


def fade(t, attack=.005, release=.01):
    return np.clip(t / attack, 0, 1) * np.clip((t[-1] - t) / release, 0, 1)


def noise(t, low, high, order=2):
    filt = signal.butter(order, (low, high), btype="bandpass", fs=RATE, output="sos")
    out = signal.sosfilt(filt, RNG.normal(size=len(t)))
    return out / (3.4 * np.std(out))


def chirp(t, start, end, rate=1.0, bend=0, vibrato=9):
    hz = start + (end - start) * (t/t[-1])**rate + bend * np.sin(TAU * vibrato * t)
    return np.sin((TAU / RATE) * np.cumsum(hz))


def drum(t):
    return (chirp(t, 175, 47, .28) + noise(t, 80, 3200) * .23) * np.exp(-15 * t)


def note(midi, duration, instrument):
    t = time(duration)
    hz = 440 * 2 ** ((midi - 69) / 12)
    phase = TAU * hz * t
    if instrument == "reed":
        # Twelfth overblow of a cylindrical clarinet, vibrato and fast pitch scoop.
        vibrato = .22 * np.sin(TAU * 5.2 * t) * (1 - np.exp(-12 * t))
        phase += .8 * np.exp(-115 * t) + vibrato
        y = np.sin(phase) + .36 * np.sin(3 * phase) + .13 * np.sin(5 * phase)
        y += .055 * np.sin(phase * 2) + .047 * noise(t, 700, 1900)
        return y * fade(t, .027, .04) * (.66 + .33*np.exp(-10*t))
    if instrument == "bellows":
        y = np.zeros_like(phase)
        for k, volume in enumerate([1, .6, .25, .22, .095, .08, .045], 1):
            y += volume * (np.sin(k * phase) + .6*np.sin(k * phase * 1.006))
        return y * fade(t, .025, .04) * (.9 - .09*np.cos(14*t))
    if instrument == "bass":
        y = np.sin(phase) + .48 * np.sin(2*phase) + .23 * np.sin(3*phase)
        return y * fade(t, .009, .05) * np.exp(-5*t)
    # Piano strings and hammer.
    y = np.zeros_like(phase)
    for k in range(1, 8):
        y += np.sin(phase * k * (1 + .00028*k*k)) * np.exp(-t*(2+k*.8)) / k
    y += .12 * noise(t, 1500, 5200) * np.exp(-120 * t)
    return y * fade(t, .003, .13)


def compose():
    # "Хамалска ръченица" in 7/8 (2+2+3) with accordion and clarinet.
    step = .19
    base = np.zeros_like(time(48*7*step))
    rush = np.zeros_like(base)
    harmony = {
        "d": (38, [57, 62, 65]), "a": (33, [57, 61, 64]),
        "g": (31, [55, 58, 62]), "b": (34, [58, 62, 65]),
        "c": (36, [55, 60, 64]), "f": (41, [57, 60, 65]),
    }
    # (offset in eighth notes, MIDI note, length in eighth notes)
    phrases = [
        [(0,69,1.8),(2,72,1),(3,73,1),(4,74,2.4)],
        [(0,77,1.6),(2,76,.8),(3,74,.9),(4,73,1),(5,70,1.6)],
        [(0,69,1.4),(2,65,.9),(3,64,.9),(4,62,2.1),(6.1,64,.7)],
        [(0,65,1.8),(2,64,.8),(3,62,.8),(4,61,1),(5,64,.9),(6,69,.7)],
        [(0,70,.9),(1,69,.9),(2,67,1.3),(4,70,1),(5,74,1.4)],
        [(0,76,1.8),(2,73,1.55),(4,69,1.1),(5,67,.7),(6,64,.8)],
        [(0,65,1.8),(2,69,1.55),(4,62,2.7)],
        [(1,62,.8),(2,65,.9),(3,67,.8),(4,69,1.8)],
        [(0,74,.9),(1,77,.9),(2,81,1.7),(4,79,1.7),(6,77,.8)],
        [(0,76,1.75),(2,72,1.75),(4,67,1.1),(5,69,1.2)],
        [(0,70,1.8),(2,74,.9),(3,77,.9),(4,79,2.5)],
        [(0,77,1.2),(2,76,1.5),(4,73,.8),(5,74,.85),(6,76,.8)],
        [(0,77,.9),(1,74,.95),(2,70,1.75),(4,67,1.2),(5,70,1.4)],
        [(0,69,1.75),(2,65,1.8),(4,62,2.5)],
        [(0,64,1.2),(2,67,.95),(3,65,.9),(4,64,.88),(5,62,.9),(6,61,.8)],
        [(0,62,1.65),(2,69,1.7),(4,74,2.7)],
    ]
    # The second section is an accordion response. The final strain hands
    # the tune back to the clarinet and exchanges phrases every two bars.
    answer = [
        [(0,65,1.8),(2,64,.85),(3,62,.85),(4,65,1.3),(5.5,69,1.25)],
        [(0,67,1.6),(2,64,1.5),(4,61,1),(5,64,1.6)],
        [(0,62,1.7),(2,57,1.6),(4,62,1.6),(6,64,.72)],
        [(0,67,.9),(1,65,.9),(2,64,1.6),(4,64,1),(5,61,1.4)],
        [(0,62,1.5),(2,67,1.75),(4,70,2.1),(6,69,.85)],
        [(0,67,1.55),(2,69,1.4),(4,73,.8),(5,76,1.36)],
        [(0,77,1.65),(2,74,1.6),(4,69,1.55),(6,65,.9)],
        [(0,62,2.8),(4,69,1),(5,70,1.5)],
        [(0,72,1.8),(2,69,1.4),(4,65,2.1)],
        [(0,64,1),(1,67,.8),(2,72,1.5),(4,76,.8),(5,72,1.5)],
        [(0,74,1.4),(2,70,1.7),(4,65,.9),(5,70,1.6)],
        [(0,69,1.8),(2,73,1.75),(4,76,2.3)],
        [(0,79,1.6),(2,74,1.5),(4,70,1.2),(5,67,1.4)],
        [(0,69,1.7),(2,74,1.8),(4,77,2.4)],
        [(0,76,1.8),(2,73,1.8),(4,69,1.6),(6,67,.7)],
        [(0,65,1),(1,64,.81),(2,62,1.55),(4,62,2.7)],
    ]
    thump = drum(time(.25))
    for absolute_bar, chord in enumerate("dadagaddfcbagdad" * 3):
        part, bar = divmod(absolute_bar, 16)
        root, triad = harmony[chord]
        start = absolute_bar * 7 * step
        shift = [0, -2, 0][part]
        root += shift
        triad = [x + shift for x in triad]
        accordion = part == 1 or (part == 2 and bar // 2 in (1, 3, 5))
        lead = "bellows" if accordion else "reed"
        for pos, pitch in [(0,root),(2,root+7),(4,root)]:
            add(base, start+pos*step, note(pitch, .29, "bass"), .65)
            add(base, start+pos*step, thump, .28)
            for tone in triad:
                add(base, start+(pos+.87)*step, note(tone, .17, "bellows"), .091)
        tune = answer if accordion else phrases
        for pos, pitch, length in tune[bar]:
            pitch += shift
            ornament = pitch - 1 if pitch in (69,74,77) else pitch + 2
            when = start + pos * step
            if pos == 0 and bar in (1, 4, 9, 14):
                add(base, when - .064, note(ornament, .063, "reed"), .42)
            add(base, when, note(pitch, length*step, lead), .235 if accordion else .62)
            if part == 2 and length > 1.65:
                add(base, when + step * .7, note(pitch-12, length*step*.5, "piano"), .31)
            if accordion:
                add(rush, when, note(pitch+12, length*step, "reed"), .32)
            else:
                add(rush, when, note(pitch-12, length*step, "bellows"), .22)
        for hit in range(7):
            t = time(.105)
            add(rush, start+step*hit, noise(t, 5800, 9900)*np.exp(-44*t), .36)
            if hit in (0, 2, 4):
                add(rush, start+step*hit, thump, .56)
            if hit in ((1, 5) if accordion else (1, 3, 5, 6)):
                snap = noise(t, 450, 4800) + chirp(t, 380, 180, .21)
                add(rush, start+step*hit, snap*np.exp(-33*t), .37)
    for name, layer in [("music",base),("music_rush",rush)]:
        layer = layer + np.roll(layer, int(RATE * .083))*.1 + np.roll(layer, int(RATE * .19))*.064
        save(name, np.tanh(.68*layer), 5)


def atmospheres():
    t = time(9)
    city = noise(t, 80, 540) * .58 + noise(t, 3600, 5600) * .035
    for start, freq in [(1.3,1540), (1.57,1400), (5.9,1920), (6.2,1780), (7.2,2020)]:
        x = time(.18)
        add(city, start, chirp(x, freq, freq+460, .7, 95, 10) * fade(x,.05,.07), .24)
    x = time(.32)
    for st in (3.4,3.8):
        add(city, st, (chirp(x,330,310)+chirp(x,395,381))*fade(x,.09,.13), .13)
    waves = 1 + .28*np.sin(TAU * t * (2/9)) + .15*np.sin(TAU*t/9)
    gust = noise(t, 100, 800) * waves
    rain = noise(t, 600, 6500) * waves
    sea = noise(t, 70, 1650) * (.25 + .75 * np.sin(TAU*t*(2/9))**2)
    for tag, clip in [("city",city), ("wind",gust), ("rain",rain), ("sea",sea)]:
        save("amb_"+tag, clip*fade(t,.05,.08), 1)


def sfx():
    def burst(tag, length, low, high, freq, decay, pitch=.63, tone=.5):
        t = time(length)
        y = tone * chirp(t, freq, freq*pitch, .27) + noise(t, low, high)
        save(tag, y * np.exp(-decay*t) * fade(t,.001,.02))

    burst("step",.21,100,1800,175,25)
    burst("step_ice",.26,900,7400,175,23,tone=.35)
    burst("step_wood",.21,490,2120,490,25,tone=.95)
    burst("step_mud",.25,85,1100,260,16,pitch=.38)
    burst("step_metal",.25,620,7400,720,24,pitch=.94)
    burst("click",.095,560,5500,890,30,pitch=1.54,tone=2.2)
    burst("hit",.41,80,3600,225,17,tone=.72,pitch=.23)
    burst("drop",.38,70,860,185,17,tone=.87,pitch=.28)
    burst("grab",.2,160,1740,230,18,tone=.82,pitch=2.15)
    burst("jump",.32,330,920,140,11,pitch=5,tone=1.12)
    burst("roll",.71,80,510,183,5,tone=.18)
    burst("metal",.64,300,7700,865,10,pitch=.98)
    for tag, freq, end in [("throw", 97, 470), ("special", 111, 950),
                           ("spring", 123, 635), ("open", 331, 165),
                           ("spin", 94, 146), ("creak", 420, 263)]:
        t = time(.89 if tag in ("spin","creak") else .52)
        y = chirp(t, freq, end, .76, 80 if tag == "spring" else 23, 12)
        amp = 1 if tag in ("throw","special","spring") else .7 + .25*np.sin(TAU*23*t)
        y += noise(t, 240, 1680) * (.28 if tag not in ("throw","special") else 1.8)
        save(tag, y*fade(t,.053,.17)*amp)
    for tag, lo, hi, count in [("glass",1450,5600,33), ("wood",121,860,12),
                              ("pot",790,1710,16), ("water",230,1890,80)]:
        t = time(.89)
        y = noise(t,100,6500) * np.exp(-6*t)
        if tag in ("wood","pot"):
            add(y,0,drum(time(.3)),1)
        for _ in range(count):
            x = time(RNG.uniform(.04,.33))
            f = RNG.uniform(lo,hi)
            start = RNG.uniform(0,.71)**1.5
            decay = 8 if tag == "glass" else 25
            fragment = chirp(x,f,f*(1.9 if tag == "water" else .93))
            add(y,start,fragment*np.exp(-decay*x), .32*(1.1-start))
        save(tag, y*fade(t,.001,.05))

    t = time(1.02)
    stairs = np.zeros_like(t)
    for n in range(5):
        add(stairs,n*.18,drum(time(.29)), 1.0-n*.14)
    save("fall",stairs)
    for name, notes, instrument, speed in [
            ("piano",[48,55,61,66],"piano",.03), ("win",[62,65,69,74,77,81],"bellows",.108),
            ("fail",[65,64,61,55],"reed",.24), ("replay",[45,52,55,61],"bellows",.21)]:
        duration = 1.35 if name == "replay" else .93
        y = np.zeros_like(time(len(notes)*speed+duration))
        for i, pitch in enumerate(notes):
            add(y, i*speed, note(pitch, duration if i == len(notes)-1 else
                                (.85 if name in ("piano","replay") else speed), instrument))
        save(name,y)

    # Character efforts, cries, and neighbourhood animals.
    for tag, freq, end, pulses, duration in [
        ("dog",256,107,2,.34), ("hen",662,451,4,.167), ("pant",135,120,2,.5),
        ("effort",146,181,1,.48), ("panic",560,322,1,.64),
        ("laugh",261,193,4,.188), ("grandpa",124,86,3,.29)]:
        y = np.zeros_like(time(duration*pulses))
        x = time(duration*.83)
        for i in range(pulses):
            f = freq*RNG.uniform(.88,1.09)
            tone = chirp(x,f,end,.85,19,10)
            rough = 2 if tag == "dog" else 1
            voc = np.tanh(tone*rough*2) + .32*chirp(x,f*3,end*3,.85,38,10)
            hiss = noise(x,200,2450)
            if tag == "pant":
                voc = .042*voc + hiss
            elif tag in ("dog","effort"):
                voc += .8*hiss
            add(y,duration*i,voc*fade(x,.026,duration*.49))
        save(tag,y)


if __name__ == "__main__":
    compose()
    atmospheres()
    sfx()
