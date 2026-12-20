#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
"""Generate the Magi sound theme, synthesized from scratch with no third-party samples.

The sounds form one family: soft glass and wood timbres in E major pentatonic, gentle
attacks, a short reverb and no harsh brightness. They follow the spirit of the macOS
sounds without copying them. Output goes to theme/sounds/Magi/stereo/*.oga in the
repository by default, using the freedesktop names that Plasma looks up.

Requires numpy and ffmpeg (with libvorbis).
"""
import argparse
import subprocess
import tempfile
import wave
from pathlib import Path
import numpy as np

SR = 48000
OUT = Path(__file__).resolve().parent.parent/'theme/sounds/Magi'
rng = np.random.default_rng(7)

# ---------- notes (E major pentatonic) ----------
N = {'E4': 329.63, 'Fs4': 369.99, 'Gs4': 415.30, 'B4': 493.88, 'Cs5': 554.37,
     'E5': 659.26, 'Fs5': 739.99, 'Gs5': 830.61, 'B5': 987.77, 'Cs6': 1108.73, 'E6': 1318.51,
     'E3': 164.81, 'B3': 246.94, 'Gs3': 207.65, 'Cs4': 277.18, 'A3': 220.0}

def t(d): return np.arange(int(SR*d))/SR

def env(d, attack=.004, decay=.4):
    x = t(d); e = np.exp(-x/decay)
    a = np.minimum(1, x/attack); return e*a*a*(3-2*a)

def glass(f, d=.9, decay=.35, brightness=1.0):
    """Small glass bell: slightly inharmonic partials, the higher ones fade first."""
    x = t(d); s = np.zeros_like(x)
    for r, a, k in ((1, 1, 1), (2.0, .32*brightness, .6), (3.01, .14*brightness, .4), (4.17, .06*brightness, .28), (5.43, .025*brightness, .2)):
        s += a*np.sin(2*np.pi*f*r*x + rng.uniform(0, 6.28))*np.exp(-x/(decay*k))
    return s*np.minimum(1, x/.003)

def wood(f, d=.5, decay=.16):
    """Soft marimba: warm fundamental and very short upper partials."""
    x = t(d); s = np.sin(2*np.pi*f*x)*np.exp(-x/decay)
    s += .35*np.sin(2*np.pi*f*3.93*x)*np.exp(-x/(decay*.25))
    s += .12*np.sin(2*np.pi*f*9.2*x)*np.exp(-x/(decay*.1))
    return s*np.minimum(1, x/.002)

def bubble(f0, f1, d=.12):
    """Droplet: a sine with a glissando and a fast decay."""
    x = t(d); f = f0*(f1/f0)**(x/d); ph = 2*np.pi*np.cumsum(f)/SR
    return np.sin(ph)*env(d, .002, d/3)

def pad(fs, d=1.6, attack=.35, decay=.8):
    """Pad: detuned, filtered saw waves with a slow attack."""
    x = t(d); s = np.zeros_like(x)
    for f in fs:
        for det in (-.004, 0, .004):
            ph = (f*(1+det)*x + rng.uniform()) % 1
            s += (2*ph - 1)
    s = lowpass(s, 1800)
    e = np.minimum(1, x/attack)**2 * np.exp(-np.maximum(0, x - attack)/decay)
    return s*e/len(fs)/3

def noise(d, f0, f1, q=.3):
    """Filtered hiss with a frequency sweep (trash, shutter)."""
    n = rng.standard_normal(int(SR*d)); y = np.zeros_like(n); lp = bp = 0.0
    fc = f0*(f1/f0)**(np.arange(len(n))/len(n))
    for i in range(len(n)):   # state variable filter
        g = 2*np.sin(np.pi*fc[i]/SR); hp = n[i] - lp - q*bp; bp += g*hp; lp += g*bp; y[i] = bp
    return y/np.max(np.abs(y)+1e-9)

def lowpass(s, fc):
    a = np.exp(-2*np.pi*fc/SR); y = np.zeros_like(s); z = 0.0
    for i, v in enumerate(s): z = (1-a)*v + a*z; y[i] = z
    return y

def seq(*parts):
    """parts: (start_s, signal, gain)."""
    end = max(int(i*SR) + len(s) for i, s, g in parts)
    y = np.zeros(end)
    for i, s, g in parts: y[int(i*SR):int(i*SR)+len(s)] += s*g
    return y

def reverb(y, mix=.14, length=.9):
    """Small room: a noise impulse response with exponential decay, different for each channel."""
    out = []
    for seed in (1, 2):
        r = np.random.default_rng(seed); n = int(SR*length)
        ir = r.standard_normal(n)*np.exp(-np.arange(n)/(SR*length/6)); ir = lowpass(ir, 5000); ir /= np.sqrt(np.sum(ir**2))
        L = len(y) + n; F = np.fft.rfft; m = 1 << (L-1).bit_length()
        w = np.fft.irfft(F(y, m)*F(ir, m), m)[:L]
        dry = np.pad(y, (0, n)); out.append(dry + mix*w)
    return np.stack(out, 1)

def save(name, y, level=-6.0, rev=.14, length=.9):
    st = reverb(y, rev, length)
    st *= 10**(level/20)/np.max(np.abs(st))
    # Trim the silent tail and fade out the end.
    a = np.max(np.abs(st), 1); idx = np.nonzero(a > 10**(-60/20))[0]; st = st[:idx[-1]+1 if len(idx) else len(st)]
    k = min(len(st), int(.03*SR)); st[-k:] *= np.linspace(1, 0, k)[:, None]
    pcm = (np.clip(st, -1, 1)*32767).astype('<i2')
    with tempfile.NamedTemporaryFile(suffix='.wav') as tmp:
        with wave.open(tmp.name, 'wb') as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', tmp.name, '-c:a', 'libvorbis', '-q:a', '6',
                        str(OUT/'stereo'/f'{name}.oga')], check=True)


# ---------- ambient timbres (session): organic, no saw waves ----------
def bloom(fs, d=4.0, attack=1.4, decay=1.6, sustain=1.2):
    """Blooming pad: sines with 2nd and 3rd harmonics, slow chorus and light vibrato, brightness opening with the envelope."""
    x = t(d); s = np.zeros_like(x)
    e = np.minimum(1, x/attack)**1.6
    e = e*np.where(x < attack+sustain, 1, np.exp(-(x-attack-sustain)/decay))
    for f in fs:
        for det, phase in ((-.0035, .3), (0, 1.7), (.0035, 4.1)):
            vib = 1 + .0016*np.sin(2*np.pi*(4.6+det*300)*x + phase)
            ph = 2*np.pi*np.cumsum(f*(1+det)*vib)/SR
            s += np.sin(ph) + .28*e*np.sin(2*ph+phase) + .09*e*e*np.sin(3*ph+phase)
    return s*e/(3*len(fs))

def fm_bell(f, d=2.5, index=2.2, ratio=3.5, decay=.9):
    """Glass FM bell: the modulation index falls, so the brightness fades before the note."""
    x = t(d); I = index*np.exp(-x/(decay*.35))
    m = np.sin(2*np.pi*f*ratio*x)
    s = np.sin(2*np.pi*f*x + I*m)*np.exp(-x/decay)
    return s*np.minimum(1, x/.004)

def breath(d, f0, f1, attack=.8):
    """Filtered breath of air that swells and fades."""
    x = t(d); e = np.sin(np.pi*np.minimum(1, x/d))**2
    return noise(d, f0, f1, .9)*e*.5

def long_reverb(y, mix=.42, length=3.2):
    return reverb(y, mix, length)

def drop(f0, f1, d=.14, decay=None, body=.08):
    """The family's texture (the one in message-sent): a pure gliding sine with a little body."""
    x = t(d); f = f0*(f1/f0)**np.minimum(1, x/(d*.6)); ph = 2*np.pi*np.cumsum(f)/SR
    return (np.sin(ph) + body*np.sin(2*ph))*env(d, .003, decay or d/3)

def fm_texture(fs, d=5.0, attack=1.6, decay=1.4, sustain=1.0, ratio=2.0):
    """Sustained FM shimmer (not bells): the slowly breathing index gives the warm metal of late-90s startup sounds."""
    x = t(d); s = np.zeros_like(x)
    e = np.minimum(1, x/attack)**2*np.where(x < attack+sustain, 1, np.exp(-(x-attack-sustain)/decay))
    for i, f in enumerate(fs):
        for det in (-.003, .003):
            I = .6 + .9*e*(.5 + .5*np.sin(2*np.pi*(.35+.11*i)*x + i))
            s += np.sin(2*np.pi*f*(1+det)*x + I*np.sin(2*np.pi*f*ratio*(1+det)*x))
    return s*e/(2*len(fs))

def drops(*notes):
    """Shortcut for a sequence of drops; notes = (start, f0, f1, duration, gain)."""
    return seq(*[(i, drop(f0, f1, d), g) for i, f0, f1, d, g in notes])

def pluck(f, d=1.2, brightness=.5, decay=.996):
    """Plucked string (Karplus-Strong): wood and gut, like a koto or a muted guitar."""
    n = int(SR/f); buf = rng.uniform(-1, 1, n); buf = lowpass(buf, 1500 + 6000*brightness)
    y = np.zeros(int(SR*d)); i = 0
    for k in range(len(y)):
        j = (i+1) % n; v = decay*.5*(buf[i] + buf[j]); y[k] = buf[i]; buf[i] = v; i = j
    return y*np.minimum(1, t(d)/.002)

def kalimba(f, d=.9, decay=.35):
    """Metal tine on a wooden box: warm fundamental, a fleeting high partial and a small knock."""
    x = t(d)
    s = np.sin(2*np.pi*f*x)*np.exp(-x/decay) + .22*np.sin(2*np.pi*f*5.4*x)*np.exp(-x/.035)
    s += .3*np.sin(2*np.pi*f*.5*x)*np.exp(-x/.03)
    return s*np.minimum(1, x/.0015)

def warm_bell(f, d=1.4, decay=.6):
    """Warm bell: the session FM sound, but short and low, without the glassy brightness."""
    return fm_bell(f, d, .9, 2.0, decay)

def mini_bloom(fs, d=1.0, attack=.03, sustain=.12):
    """Miniature bloom: the login pad with a fast attack and a touch of FM shimmer."""
    return bloom(fs, d, attack, d*.3, sustain) + .25*fm_texture(fs[-1:], d, attack*2, d*.3, sustain, 2.0)

E2, B2 = N['E3']/2, N['B3']/2
S = {}
# Each family has its own material; all of them live in E pentatonic, in the low-mid register.
# ALERTS = kalimba · MESSAGES = water drops · SUCCESS = warm bell · ERRORS = low wood
# DEVICES/POWER = mini bloom · BATTERY = muted kalimba · ACTIONS = physical noises
S['bell'] = (seq((0, kalimba(N['B4']), 1), (.08, kalimba(N['E4'], 1.0, .4), .7)), -9)
S['bell-window-system'] = S['bell']
S['dialog-information'] = (kalimba(N['Gs4'], 1.0, .4), -10)
S['dialog-question'] = (seq((0, kalimba(N['E4'], .6, .25), .9), (.13, kalimba(N['B4'], 1.0, .4), .85)), -10)
S['dialog-warning'] = (seq((0, wood(N['B4'], .4, .14), 1), (.13, wood(N['Fs4'], .6, .2), .9)), -8)
S['dialog-warning-auth'] = S['dialog-warning']
S['dialog-error'] = (seq((0, wood(N['E3'], .6, .22), 1), (.15, wood(N['E3'], .8, .26), .8)), -6)
S['dialog-error-serious'] = (seq((0, wood(N['Gs3'], .5, .2), 1), (.15, wood(N['E3'], .9, .3), .9)), -6)
S['dialog-error-critical'] = (seq((0, wood(N['Cs4'], .4, .18), 1), (.12, wood(N['A3'], .4, .18), .9), (.24, wood(N['E3'], 1.0, .35), .95)), -5)
S['window-attention'] = (seq((0, kalimba(N['E4'], .4, .15), 1), (.14, kalimba(N['E4'], .6, .2), .8)), -10)
# Messages: water.
S['message-new-instant'] = (seq((0, bubble(N['B4'], N['E5'], .09), 1), (.11, bubble(N['Gs4'], N['B4'], .11), .8)), -10)
S['message-sent-instant'] = (bubble(N['E5'], N['B5'], .1), -12)
S['message-new-email'] = (seq((0, bubble(N['E4'], N['B4'], .1), .9), (.1, bubble(N['B4'], N['E5'], .1), .9), (.21, warm_bell(N['E4'], 1.4, .5), .5)), -10)
S['message-attention'] = (seq((0, bubble(N['Cs5'], N['E5'], .08), 1), (.14, bubble(N['Cs5'], N['E5'], .1), .85)), -11)
S['message-highlight'] = (bubble(N['Gs4'], N['Cs5'], .12), -12)
S['message-contact-in'] = (bubble(N['E4'], N['B4'], .14), -12)
S['message-contact-out'] = (bubble(N['B4'], N['E4'], .14), -12)
S['phone-incoming-call'] = (seq(*[(r*1.3 + i*.17, kalimba(n, .8, .3), .9) for r in range(3) for i, n in enumerate((N['E4'], N['B4'], N['Fs4'], N['B4']))]), -7)
S['alarm-clock-elapsed'] = (seq(*[(i*.6 + j*.13, kalimba(N['B4'], .5, .18), .95) for i in range(4) for j in range(2)]), -6)
# Success and failure.
S['complete'] = (seq((0, warm_bell(N['B3'], 1.6, .6), .9), (.1, warm_bell(N['E4'], 1.8, .7), .8)), -9)
S['completion-success'] = S['complete']; S['outcome-success'] = S['complete']; S['complete-media-burn'] = S['complete']
S['game-over-winner'] = (seq((0, warm_bell(N['E4'], 1.6), .8), (.12, warm_bell(N['B4'], 1.6), .8), (.24, warm_bell(N['E5'], 2.0, .8), .7)), -8)
S['outcome-failure'] = (seq((0, wood(N['B3'], .4, .15), 1), (.14, wood(N['Gs3'], .7, .25), .9)), -8)
S['completion-fail'] = S['outcome-failure']; S['complete-media-error'] = S['outcome-failure']; S['game-over-loser'] = S['outcome-failure']
S['completion-partial'] = (warm_bell(N['Gs4'], 1.0, .35), -12)
S['completion-rotation'] = (wood(N['B4'], .15, .04), -15)
# Devices and power: mini bloom.
S['device-added'] = (seq((0, mini_bloom([N['E3'], N['B3']], .9), 1), (.12, mini_bloom([N['E4'], N['B4']], 1.2), .8)), -9)
S['device-removed'] = (seq((0, mini_bloom([N['E4'], N['B4']], .9), 1), (.12, mini_bloom([N['E3'], N['B3']], 1.2), .8)), -9)
S['media-insert-request'] = (seq((0, mini_bloom([N['Gs3'], N['E4']], .7), 1), (.25, mini_bloom([N['Gs3'], N['E4']], .9), .8)), -10)
S['power-plug'] = (mini_bloom([E2*2, N['B3'], N['E4'], N['Fs4']], 1.4, .09, .35), -8)
S['power-unplug'] = (seq((0, mini_bloom([N['B3'], N['E4'], N['Fs4']], .6, .02, .15), .9), (.1, mini_bloom([E2*2, N['B3']], 1.1, .02, .3), .9)), -9)
# Battery: muted kalimba (shorter and duller).
S['battery-low'] = (seq((0, kalimba(N['Fs4'], .4, .12), 1), (.22, kalimba(N['E4'], .5, .14), .9)), -8)
S['battery-caution'] = (seq(*[(i*.22, kalimba(N['Fs4'], .4, .12), 1) for i in range(3)]), -7)
S['battery-full'] = (seq((0, mini_bloom([N['E3'], N['B3'], N['E4']], 1.6, .12, .4), 1), (.2, warm_bell(N['B4'], 1.6, .6), .35)), -9)
# Session: an E sus2 chord (calmer than major) that blooms, plus a sustained FM shimmer and no loose bells.
S['desktop-login'] = (seq((0, breath(2.6, 400, 2600), .35),
                          (.05, bloom([E2], 5.5, 1.2, 2.0, 1.4), .9),
                          (.25, bloom([N['E3'], N['B3'], N['E4'], N['Fs4'], N['B4']], 5.5, 1.6, 2.0, 1.0), 1.0),
                          (.55, fm_texture([N['B4'], N['E5'], N['Fs5']], 5.0, 1.8, 1.8, .9, 2.0), .22),
                          (.90, fm_texture([N['E5']*2], 4.0, 1.6, 1.6, .5, 1.5), .07)), -6, 'long')
S['desktop-logout'] = (seq((0, bloom([N['B3'], N['E4'], N['Fs4'], N['B4']], 3.8, .5, 1.2, .6), 1.0),
                           (0, fm_texture([N['B4'], N['E5']], 3.2, .4, 1.1, .4, 2.0), .2),
                           (.9, bloom([E2, N['E3'], N['B3']], 3.4, .8, 1.5, .4), .85),
                           (1.0, fm_texture([N['E4'], N['B4']], 3.0, .9, 1.4, .3, 2.0), .14)), -7, 'long')
S['service-login'] = (seq((0, warm_bell(N['B3'], 1.2, .45), .9), (.1, warm_bell(N['E4'], 1.4, .5), .8)), -11)
S['service-logout'] = (seq((0, warm_bell(N['E4'], 1.2, .45), .9), (.1, warm_bell(N['B3'], 1.4, .5), .8)), -11)
# Actions.
S['trash-empty'] = (seq((0, noise(.5, 1600, 250, .5)*env(.5, .03, .15), 1), (.05, drop(N['B3'], N['E3'], .3), .5)), -10)
S['screen-capture'] = (seq((0, noise(.05, 2600, 1300, .8)*env(.05, .001, .012), 1), (.07, noise(.07, 1700, 800, .8)*env(.07, .001, .02), .8)), -10)
S['camera-shutter'] = S['screen-capture']
S['audio-volume-change'] = (wood(N['E5'], .1, .02), -13)
S['button-pressed'] = (wood(N['B5'], .07, .012), -16)
S['button-pressed-modifier'] = (wood(N['E5'], .07, .012), -16)
S['theme-demo'] = S['desktop-login']

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('--output', type=Path, default=OUT,
                        help='directory that receives the sound theme (default: %(default)s)')
    OUT = parser.parse_args().output.absolute()
    (OUT/'stereo').mkdir(parents=True, exist_ok=True)
    for name, v in S.items():
        y, level = v[0], v[1]
        if len(v) > 2:   # session sounds: a large room
            save(name, y, level, rev=.42, length=3.2); continue
        save(name, y, level, rev=.10 if name in ('audio-volume-change', 'button-pressed', 'button-pressed-modifier', 'completion-rotation') else .14)
    (OUT/'index.theme').write_text('[Sound Theme]\nName=Magi\nComment=Magi theme sounds: soft synthesized glass and wood\n'
                                   'Comment[es]=Sonidos del tema Magi: cristal y madera suaves, sintetizados\n'
                                   'Inherits=ocean,freedesktop\nDirectories=stereo\nExample=theme-demo\n\n[stereo]\nOutputProfile=stereo\n')
    print(len(S), 'sounds in', OUT)
