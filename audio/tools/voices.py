"""Generate Bulgarian dialogue and timing table. See audio/README.md."""
from pathlib import Path
import ctypes as C
import sys
import json
import numpy as np
from scipy import signal
from synth import save, CACHE, ROOT, RATE

sys.path.insert(0, str(CACHE))
import espeakng_loader

tts = espeakng_loader.load_library()
source_rate = tts.espeak_Initialize(2, 0, espeakng_loader.get_data_path().encode(), 0)
assert source_rate == RATE, source_rate
buffers = []


@C.CFUNCTYPE(C.c_int, C.POINTER(C.c_int16), C.c_int, C.c_void_p)
def get_audio(samples, length, events):
    if samples and length > 0:
        buffers.append(np.ctypeslib.as_array(samples, (length,)).copy())
    return 0


tts.espeak_SetSynthCallback(get_audio)


def speak(text):
    buffers.clear()
    utf = text.encode("utf8")
    result = tts.espeak_Synth(utf, len(utf) + 1, 0, 1, 0, 1, None, None)
    if result != 0:
        raise ValueError(f"TTS failed with {result} on {text}")
    y = np.concatenate(buffers) / 32768
    y = signal.sosfilt(signal.butter(2, 85, "highpass", fs=RATE, output="sos"), y)
    active = np.where(np.abs(y) > 0.003)[0]
    y = y[max(0, active[0] - 440):active[-1] + 750]
    # Light compression and a short slap-back reflection.
    y = np.tanh(y * 2.45)
    y[840:] += y[:-840] * 0.085
    return y


def dialogue():
    # Different formants, delivery speeds, registers and expression.
    personalities = [("bg+m1", 151, 34, 47), ("bg+m3", 177, 42, 64),
                     ("bg+m4", 186, 69, 82), ("bg+m6", 174, 57, 57)]
    casts = []
    for hero, section in enumerate((ROOT / "tools/lines.txt").read_text().strip().split("\n\n")):
        voice, speed, pitch, expression = personalities[hero]
        assert tts.espeak_SetVoiceByName(voice.encode()) == 0
        for param, setting in [(1, speed), (3, pitch), (4, expression)]:
            assert tts.espeak_SetParameter(param, setting, 0) == 0
        track, entries, cursor = [], {}, 0
        for row in section.splitlines()[1:]:
            tag, text = row.split(" ", 1)
            entries[tag] = []
            for line in text.split("|"):
                clip = speak(line)
                entries[tag].append([line, round(cursor / RATE, 4), round(len(clip) / RATE, 4)])
                track += [clip, np.zeros(int(RATE * 0.65))]
                cursor += len(clip) + len(track[-1])
        save(f"voice{hero}", np.concatenate(track), quality=2)
        casts.append(entries)

    gd = "# Автоматично създадено от tools/voices.py. Реплика, начало, дължина в секунди.\n"
    gd += "const LINES = [\n"
    for cast in casts:
        gd += "\t{\n"
        for tag, lines in cast.items():
            gd += f'\t\t"{tag}": {json.dumps(lines, ensure_ascii=False)},\n'
        gd += "\t},\n"
    (ROOT / "dialogue.gd").write_text(gd + "]\n")
    tts.espeak_Terminate()


if __name__ == "__main__":
    dialogue()
