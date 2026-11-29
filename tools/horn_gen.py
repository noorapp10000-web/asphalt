#!/usr/bin/env python3
## v57: bake per-car dual-tone horns (Cairo street character per model).
## Square-ish harmonic stack + flutter + droop, 0.75s 22050Hz mono WAVs.
import wave, math, struct, os

SR = 22050
DUR = 0.75

# id: (f1, f2, extra_low, flutter, brightness) -- brightness scales upper partials
HORNS = {
    "fusion":    (420.0, 525.0, 0.0, 28.0, 1.0),
    "corolla":   (440.0, 550.0, 0.0, 30.0, 1.0),
    "c8":        (465.0, 585.0, 0.0, 32.0, 1.15),
    "gtr35":     (500.0, 630.0, 0.0, 34.0, 1.2),
    "mustang":   (350.0, 440.0, 0.0, 24.0, 0.9),
    "centenario":(520.0, 655.0, 0.0, 36.0, 1.25),
    "hiace":     (310.0, 392.0, 155.0, 22.0, 0.85),
    # bikes: thin high "bip"
    "vespa":   (620.0, 0.0, 0.0, 38.0, 1.1),
    "sonic":   (660.0, 0.0, 0.0, 40.0, 1.15),
    "mt07":    (700.0, 0.0, 0.0, 40.0, 1.15),
    "cbr600":  (720.0, 0.0, 0.0, 42.0, 1.2),
    "busa":    (740.0, 0.0, 0.0, 42.0, 1.2),
    "panigale":(780.0, 0.0, 0.0, 44.0, 1.25),
}

def horn(f1, f2, flo, flutter, bright):
    n = int(SR * DUR)
    out = []
    for i in range(n):
        t = i / SR
        # envelope: fast attack, full sustain, 90ms release
        env = min(1.0, t / 0.012) * min(1.0, max(0.0, (DUR - t) / 0.09))
        # slight pitch droop as the compressor sags
        droop = 1.0 - 0.006 * t
        am = 1.0 + 0.12 * math.sin(2 * math.pi * flutter * t)
        def voice(f):
            if f <= 0.0: return 0.0
            p = 2 * math.pi * f * droop * t
            return math.sin(p) + 0.35 * bright * math.sin(3 * p) + 0.12 * bright * math.sin(5 * p)
        s = voice(f1) + voice(f2) + 0.6 * voice(flo)
        out.append(s * env * am)
    peak = max(abs(v) for v in out) or 1.0
    return [int(0.8 * v / peak * 32767) for v in out]

os.makedirs("assets/audio/horns", exist_ok=True)
for cid, (f1, f2, flo, fl, br) in HORNS.items():
    data = horn(f1, f2, flo, fl, br)
    with wave.open("assets/audio/horns/%s.wav" % cid, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(struct.pack("<%dh" % len(data), *data))
    print(cid, f1, f2, "ok")
