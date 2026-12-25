"""Music-box synthesizer with world-speed stems (CPU only, no samples, no models).

Physically-motivated synthesis: cantilever comb tines (modes 1 : 6.27 : 17.55) + pin click, small wooden
body IR, governor flutter and an algorithmic room. Also renders a varispeed "unwind" (pitch and tempo sink
together until the spring stops), a "spin-up", a church-style bell and a wind-up key ratchet.

Default score: "Stille Nacht" (Franz Xaver Gruber, 1818) - public domain. Replace MEL/HAR with your own.
usage: python musicbox_synth.py <out_dir>
"""
import json, hashlib, sys
from pathlib import Path
import numpy as np, soundfile as sf
from scipy.signal import fftconvolve, butter, sosfilt

SR = 48000
OUT = Path(sys.argv[1]); OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(1818)
BPM = 96.0                       # quarter notes, 3/4
BEAT = 60.0 / BPM
N = {n: i for i, n in enumerate(['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'])}
def hz(name):
    p, o = name[:-1], int(name[-1]); return 440.0 * 2 ** ((N[p] + TRANSPOSE + 12 * (o + 1) - 69) / 12)

# ---- score: theme (melody, beats) + oom-pah-pah harmony per bar -------------------
TRANSPOSE = 2   # written in C major, rendered in D major
MEL = [[('G4',1.5),('A4',0.5),('G4',1)],[('E4',3)],[('G4',1.5),('A4',0.5),('G4',1)],[('E4',3)],
       [('D5',2),('D5',1)],[('B4',3)],[('C5',2),('C5',1)],[('G4',3)],
       [('A4',2),('A4',1)],[('C5',1.5),('B4',0.5),('A4',1)],[('G4',1.5),('A4',0.5),('G4',1)],[('E4',3)],
       [('A4',2),('A4',1)],[('C5',1.5),('B4',0.5),('A4',1)],[('G4',1.5),('A4',0.5),('G4',1)],[('E4',3)],
       [('D5',2),('D5',1)],[('F5',1.5),('D5',0.5),('B4',1)],[('C5',3)],[('E5',3)],
       [('C5',1.5),('G4',0.5),('E4',1)],[('G4',1.5),('F4',0.5),('D4',1)],[('C4',3)],[('C4',3)]]
C=('C3',['E4','G4']); G7=('G2',['F4','B4']); F=('F2',['F4','A4'])
HAR = [C,C,C,C,G7,G7,C,C,F,F,C,C,F,F,C,C,G7,G7,C,C,C,G7,C,C]
PICKUP = []

def events(repeats=2, pickup=True):
    ev, t = [], 0.0
    if pickup:                               
        for n, b in PICKUP: ev.append((t, n, 0.8)); t += b * BEAT
    for r in range(repeats):
        for bar in range(len(MEL)):
            b0 = t
            for n, b in MEL[bar]:
                ev.append((t, n, 1.0 if r == 0 else 1.05)); t += b * BEAT
            root, ch = HAR[bar]
            ev.append((b0, root, 0.55))
            for k in (1, 2):
                for c in ch: ev.append((b0 + k * BEAT, c, 0.32))
            if r == 1 and bar in (3, 11):              # second pass: little octave ornaments
                ev.append((b0 + 2.5 * BEAT, MEL[bar][0][0][:-1] + str(int(MEL[bar][0][0][-1]) + 1), 0.35))
    return ev, t

# ---- comb tine: clamped-free beam modes 1 : 6.27 : 17.55, pitch-dependent decay ------------
def tine(f, amp, dur=4.0):
    n = int(dur * SR); t = np.arange(n) / SR
    det = 2 ** (rng.normal(0, 1.6) / 1200)       # a few cents of real-comb mistuning
    f = f * det
    tau = np.clip(2.6 * (523.0 / f) ** 0.55, 0.35, 4.0)
    y = np.sin(2 * np.pi * f * t) * np.exp(-t / tau)
    for ratio, a, tr in ((6.27, 0.22, 0.09), (17.55, 0.06, 0.025)):
        fm = f * ratio
        if fm < SR * 0.45: y += a * np.sin(2 * np.pi * fm * t + rng.uniform(0, 6.28)) * np.exp(-t / tr)
    k = int(0.004 * SR)                          # pin-pluck click: short bright noise burst
    click = rng.normal(0, 1, k) * np.exp(-np.arange(k) / (0.0008 * SR)) * 0.25
    y[:k] += click
    att = np.minimum(1, t / 0.0015)
    return amp * y * att

def body_ir():
    """Small wooden box + gilded base: dense short resonant IR (~180 ms), with 2 modal humps."""
    n = int(0.18 * SR); t = np.arange(n) / SR
    ir = rng.normal(0, 1, n) * np.exp(-t / 0.035)
    for fm, q in ((410, 0.05), (1180, 0.03), (2650, 0.015)):
        ir += 0.6 * np.sin(2 * np.pi * fm * t) * np.exp(-t / q)
    ir[0] += 6.0
    return ir / np.abs(ir).sum() * 8

def render(ev, total, width=0.35):
    L = np.zeros(int((total + 5) * SR)); R = np.zeros_like(L)
    for t0, n, a in ev:
        f = hz(n); y = tine(f, a)
        i = int(t0 * SR + rng.normal(0, 0.0025) * SR)   # mechanism timing jitter ~2.5 ms
        i = max(i, 0)
        pan = np.clip((np.log2(f / 440.0)) * width * 0.5, -0.6, 0.6)  # low left, high right like a comb
        e = min(len(L), i + len(y)); seg = y[:e - i]
        L[i:e] += seg * np.sqrt(0.5 * (1 - pan)); R[i:e] += seg * np.sqrt(0.5 * (1 + pan))
    ir = body_ir()
    L = fftconvolve(L, ir)[:len(L)]; R = fftconvolve(R, np.roll(ir, 37))[:len(R)]
    return np.stack([L, R], 1)

def mech_noise(sec, level=0.004):
    n = int(sec * SR); x = rng.normal(0, 1, n)
    sos = butter(2, [900, 5000], 'bandpass', fs=SR, output='sos'); x = sosfilt(sos, x)
    gov = 1 + 0.35 * np.sin(2 * np.pi * 23.0 * np.arange(n) / SR)  # fan-governor flutter
    return np.stack([x * gov, np.roll(x, 113) * gov], 1) * level

def room(x, mix=0.16, rt=1.1):
    """Living-room ambience: exponential-decay stereo noise IR (no external IR)."""
    n = int(rt * SR); t = np.arange(n) / SR
    irl = rng.normal(0, 1, n) * np.exp(-6.9 * t / rt); irr = rng.normal(0, 1, n) * np.exp(-6.9 * t / rt)
    sos = butter(1, 5500, 'lowpass', fs=SR, output='sos'); irl = sosfilt(sos, irl); irr = sosfilt(sos, irr)
    irl /= np.sqrt((irl ** 2).sum()); irr /= np.sqrt((irr ** 2).sum())
    wl = fftconvolve(x[:, 0], irl)[:len(x)]; wr = fftconvolve(x[:, 1], irr)[:len(x)]
    return x * (1 - mix) + np.stack([wl, wr], 1) * mix * 2.2

def varispeed(x, rate):
    """Tape/motor style: rate(t) per OUTPUT sample; pitch and tempo move together."""
    pos = np.concatenate([[0], np.cumsum(rate[:-1])])
    pos = pos[pos < len(x) - 1]
    i = pos.astype(int); fr = pos - i
    return x[i] * (1 - fr)[:, None] + x[i + 1] * fr[:, None]

def norm(x, peak_db=-3.0):
    return x * (10 ** (peak_db / 20) / (np.abs(x).max() + 1e-12))

def bell(note='D4', sec=11.0):
    """Great golden bell: minor-third church-bell partials (hum, prime, tierce, quint, nominal...)."""
    f = hz(note); n = int(sec * SR); t = np.arange(n) / SR
    parts = [(0.5, 0.55, 9.0), (1.0, 0.8, 6.5), (1.2, 0.5, 5.0), (1.5, 0.28, 3.5), (2.0, 1.0, 4.2),
             (2.5, 0.25, 2.4), (3.0, 0.3, 2.0), (4.0, 0.18, 1.4), (5.33, 0.12, 0.9), (6.67, 0.08, 0.6)]
    L = np.zeros(n); R = np.zeros(n)
    for ratio, a, tau in parts:
        for side, arr in ((-1, L), (1, R)):
            fd = f * ratio * (1 + side * 0.0009 * ratio)          # doublet beating -> slow shimmer
            arr += a * np.sin(2 * np.pi * fd * t + rng.uniform(0, 6.28)) * np.exp(-t / tau)
    k = int(0.012 * SR); strike = rng.normal(0, 1, k) * np.exp(-np.arange(k) / (0.002 * SR))
    sos = butter(2, 1800, 'highpass', fs=SR, output='sos'); strike = sosfilt(sos, strike) * 0.9
    L[:k] += strike; R[:k] += strike
    att = np.minimum(1, t / 0.003)
    return room(np.stack([L * att, R * att], 1), mix=0.35, rt=3.2)

def ratchet(turns=3, clicks_per_turn=8, turn_sec=0.85, gap=0.25):
    """Wind-up key: pawl clicks on a ratchet wheel + spring creak, small brass resonances."""
    total = turns * (turn_sec + gap) + 1.0; n = int(total * SR); x = np.zeros(n)
    t0 = 0.1
    for k in range(turns):
        for c in range(clicks_per_turn):
            tt = t0 + turn_sec * (c / clicks_per_turn) ** 1.08 + rng.normal(0, 0.004)
            i = int(tt * SR); m = int(0.03 * SR); tm = np.arange(m) / SR
            cl = rng.normal(0, 1, m) * np.exp(-tm / 0.0012)
            for fm in (3100, 5200, 7900): cl += 0.5 * np.sin(2 * np.pi * fm * rng.uniform(0.97, 1.03) * tm) * np.exp(-tm / 0.006)
            x[i:i + m] += cl * rng.uniform(0.7, 1.0) * (0.85 + 0.15 * k / turns)
        cr = int(turn_sec * SR); tc = np.arange(cr) / SR             # spring tension creak, rising
        creak = sosfilt(butter(2, [300, 900], 'bandpass', fs=SR, output='sos'), rng.normal(0, 1, cr))
        x[int(t0 * SR):int(t0 * SR) + cr] += creak * 0.08 * (tc / turn_sec)
        t0 += turn_sec + gap
    st = np.stack([x, np.roll(x, 29)], 1)
    return room(st, mix=0.1, rt=0.6)

def write(name, x, desc, meta):
    p = OUT / name; sf.write(p, x.astype(np.float32), SR, subtype='PCM_24')
    h = hashlib.sha256(p.read_bytes()).hexdigest()
    meta.append({'file': name, 'seconds': round(len(x) / SR, 3), 'peak_dbfs': round(20 * np.log10(np.abs(x).max()), 2),
                 'rms_dbfs': round(10 * np.log10((x ** 2).mean() + 1e-20), 2), 'sha256': h, 'use': desc})

def render_box(repeats):
    ev, total = events(repeats=repeats)
    dry = render(ev, total)
    mech = mech_noise(len(dry) / SR)
    return norm(room(dry + mech[:len(dry)], mix=0.14), -3), total

meta = []
initial_rng_state = rng.bit_generator.state
box, total = render_box(2)
write('musicbox-full.wav', box, '', meta)
# A slice of the two-pass recording would contain the beginning of pass two,
# not pass one's decay. Render the once-only score, preserving the RNG state
# of the other stems so this local correction does not change their sound.
full_rng_state = rng.bit_generator.state
try:
    rng.bit_generator.state = initial_rng_state
    once_box, once_total = render_box(1)
finally:
    rng.bit_generator.state = full_rng_state
one = int((once_total + 2.5) * SR)
write('musicbox-once.wav', norm(once_box[:one] * np.r_[np.ones(one - SR), np.linspace(1, 0, SR)][:, None], -3),
      'theme once + natural tail', meta)

# unwinding: hold speed for the first theme pass, then the spring runs down: rate 1 -> 0
hold = int((len(PICKUP) * BEAT + len(MEL) * 3 * BEAT) * SR); fall = int(14.0 * SR)
rate = np.r_[np.ones(hold), 1 - (np.linspace(0, 1, fall) ** 1.6) * 0.995, np.full(int(0.5 * SR), 0.005)]
unwind = varispeed(box, rate); unwind = unwind * np.r_[np.ones(len(unwind) - int(1.5 * SR)), np.linspace(1, 0, int(1.5 * SR))][:, None]
write('musicbox-unwind.wav', norm(unwind, -3), '', meta)
tail_only = unwind[hold - int(1.0 * SR):]
write('musicbox-unwind-tail14s.wav', norm(tail_only, -3), '', meta)

# spin-up after the key is wound again: from 0.15 to 1.0 in 2.2 s, then full theme
up = int(2.2 * SR); rate_up = np.r_[0.15 + 0.85 * (1 - (1 - np.linspace(0, 1, up)) ** 2.2), np.ones(len(box))]
spin = varispeed(box, rate_up)[: int(26 * SR)]
spin = spin * np.r_[np.ones(len(spin) - SR), np.linspace(1, 0, SR)][:, None]
write('musicbox-spinup.wav', norm(spin, -3), '', meta)

write('bell-D.wav', norm(bell('C4'), -1.0), '', meta)
write('windup-key-ratchet-3turns.wav', norm(ratchet(3), -6), '', meta)
write('windup-key-ratchet-6turns-eager.wav', norm(ratchet(6, 8, 0.55, 0.08), -6), '', meta)

score = {'key': 'D major', 'meter': '3/4', 'bpm_quarter': BPM, 'pickup': PICKUP, 'melody_bars': MEL, 'harmony_bars': HAR,
         'synthesis': 'comb-tine modes 1:6.27:17.55 + pin click + wooden body IR + governor flutter + algorithmic room; no samples/models',
         'rule': 'music speed == world speed; unwind = varispeed (pitch and tempo together)'}
(OUT / 'score.json').write_text(json.dumps(score, ensure_ascii=False, indent=1), encoding='utf-8')
(OUT / 'receipt.json').write_text(json.dumps({'sr': SR, 'bit_depth': 24, 'generator': 'musicbox_waltz.py',
    'generator_sha256': hashlib.sha256(Path(__file__).read_bytes()).hexdigest(), 'seed': 1818, 'files': meta,
    'listening': 'not verified by ear; judge at original speed'},
    ensure_ascii=False, indent=1), encoding='utf-8')
print(json.dumps(meta, ensure_ascii=False, indent=1))
