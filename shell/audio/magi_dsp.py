# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
"""Sound settings of each output, and the audio engine that applies them.

  magi-audio dsp set JSON      change settings of the default output, and save them
  magi-audio dsp live JSON     the same without saving, while a control is moving
  magi-audio dsp mode simple|pro
  magi-audio dsp preset NAME   use a preset; also save NAME, delete NAME
  magi-audio dsp import FILE   read an equalizer in the AutoEq / Equalizer APO format
  magi-audio dsp search TEXT   find headphones in the AutoEq project (downloads its index)
  magi-audio dsp headphones PATH
                               use one of the corrections found
  magi-audio dsp sync          start, update or stop the engine for the default output
"""

import copy
import json
import math
import os
import re
import subprocess
import time
import urllib.parse
import urllib.request
from pathlib import Path

CONFIG = Path.home() / ".config/magi-dsp.json"
ENGINE = Path.home() / ".local/lib64/magi/ladspa/magi-dsp.so"
CACHE = Path.home() / ".cache/magi/autoeq-index.md"
AUTOEQ = "https://raw.githubusercontent.com/jaakkopasanen/AutoEq/master/results/"
SERVICE = "magi-dsp.service"
BANDS = 10      # the engine has two more, for the bass and treble controls
PEAK, LOW, HIGH = 0, 1, 2

DEFAULT = {
    "enabled": False,
    "preset": "Flat",
    "bass": 0, "treble": 0,
    "bands": [],            # [type, frequency, gain, Q]
    "loudness": {"on": False, "bass": 8, "treble": 3, "reference": 80},
    "spatial": {"on": False, "type": "hrtf", "angle": 30, "room": 40, "crossfeed": 45},
    "compressor": {"on": False, "threshold": -18, "ratio": 2, "knee": 10, "attack": 20, "release": 250, "makeup": 2},
    "limiter": {"on": True, "ceiling": -1, "release": 60},
}
PRESETS = {
    "Flat": [],
    "Warm": [[LOW, 120, 2.5, 0.7], [PEAK, 300, 1, 0.8], [HIGH, 7000, -2, 0.7]],
    "Bright": [[LOW, 120, -1, 0.7], [PEAK, 3200, 1.5, 0.9], [HIGH, 8000, 2.5, 0.7]],
    "Voice": [[LOW, 140, -4, 0.7], [PEAK, 320, -1.5, 1], [PEAK, 2800, 3, 0.9], [HIGH, 9000, -1, 0.7]],
    "Small speakers": [[LOW, 90, -6, 0.7], [PEAK, 190, 3, 1], [PEAK, 900, -1.5, 1.2], [PEAK, 3500, 1.5, 1]],
}
# Limits of every value, whatever asks for it.
LIMITS = {
    "bass": (-12, 12), "treble": (-12, 12),
    "loudness": {"bass": (0, 12), "treble": (0, 8), "reference": (30, 100)},
    "spatial": {"angle": (22, 60), "room": (0, 100), "crossfeed": (0, 100)},
    "compressor": {"threshold": (-60, 0), "ratio": (1, 20), "knee": (0, 18), "attack": (0.1, 200),
                   "release": (5, 2000), "makeup": (0, 24)},
    "limiter": {"ceiling": (-12, 0), "release": (10, 1000)},
}


def run(*args):
    try:
        return subprocess.run(args, capture_output=True, text=True, env=dict(os.environ, LC_ALL="C")).stdout
    except OSError:
        return ""


def load():
    try:
        data = json.loads(CONFIG.read_text())
        if not isinstance(data, dict):
            raise ValueError
    except (OSError, ValueError):
        data = {}
    for key, kind, value in (("mode", str, "simple"), ("outputs", dict, {}), ("presets", dict, {})):
        if not isinstance(data.get(key), kind):
            data[key] = value
    return data


def save(data):
    CONFIG.parent.mkdir(parents=True, exist_ok=True)
    temporary = CONFIG.with_suffix(".tmp")
    temporary.write_text(json.dumps(data, ensure_ascii=False, indent=1))
    temporary.replace(CONFIG)


def number(value, low, high, fallback):
    if isinstance(value, bool) or not isinstance(value, (int, float)) or not math.isfinite(value):
        return fallback
    return min(high, max(low, value))


def clean_bands(bands):
    result = []
    for band in bands if isinstance(bands, list) else []:
        if isinstance(band, list) and len(band) == 4:
            kind = band[0] if band[0] in (PEAK, LOW, HIGH) else PEAK
            result.append([kind, number(band[1], 20, 20000, 1000), number(band[2], -24, 24, 0), number(band[3], 0.1, 20, 1)])
    return result[:BANDS]


def merge(profile, changes):
    """Apply changes over a profile, dropping unknown keys and limiting the values."""
    result = copy.deepcopy(profile)
    for key, value in (changes if isinstance(changes, dict) else {}).items():
        if key == "bands":
            result["bands"] = clean_bands(value)
        elif key == "enabled":
            result["enabled"] = bool(value)
        elif key == "preset":
            result["preset"] = str(value)[:80]
        elif key in ("bass", "treble"):
            result[key] = number(value, *LIMITS[key], result[key])
        elif key in DEFAULT and isinstance(value, dict):
            for name, item in value.items():
                if name == "on":
                    result[key]["on"] = bool(item)
                elif name == "type" and key == "spatial":
                    result[key]["type"] = "crossfeed" if item == "crossfeed" else "hrtf"
                elif name in LIMITS[key]:
                    result[key][name] = number(item, *LIMITS[key][name], result[key][name])
    return result


def profile_of(data, output):
    return merge(DEFAULT, data["outputs"].get(output, {}))


def default_output():
    return run("pactl", "get-default-sink").strip()


def response(kind, frequency, gain, q, f, rate=48000):
    """Gain in dB of one band at a frequency: the same filter the engine runs."""
    a = 10 ** (gain / 40)
    w = math.tan(math.pi * min(frequency, rate * 0.49) / rate)
    if kind == PEAK:
        k = 1 / (q * a)
        m = (1, k * (a * a - 1), 0)
    elif kind == LOW:
        k = 1 / q
        w /= math.sqrt(a)
        m = (1, k * (a - 1), a * a - 1)
    else:
        k = 1 / q
        w *= math.sqrt(a)
        m = (a * a, k * (1 - a) * a, 1 - a * a)
    x = math.tan(math.pi * f / rate) / w
    top = complex(m[0] * (1 - x * x) + m[2], (m[0] * k + m[1]) * x)
    return 20 * math.log10(max(1e-9, abs(top / complex(1 - x * x, k * x))))


def all_bands(profile):
    return profile["bands"] + [[LOW, 105, profile["bass"], 0.7], [HIGH, 8000, profile["treble"], 0.7]]


def loudness_gain(profile, volume_db):
    """Bass and treble that keep the balance when the volume is below the reference.

    The ear loses bass faster than the rest as the level drops (ISO 226); between 60 and
    80 phon the low end needs about 0.4 dB for each dB, and the top about 0.1.
    """
    loudness = profile["loudness"]
    if not loudness["on"]:
        return 0, 0
    below = max(0, 60 * math.log10(loudness["reference"] / 100) - volume_db)
    return min(loudness["bass"], below * 0.4), min(loudness["treble"], below * 0.1)


def preamp(profile, extra=(0, 0)):
    """Room for the highest boost of the whole curve, so that it never clips."""
    bands = [b for b in all_bands(profile) + [[LOW, 105, extra[0], 0.6], [HIGH, 9000, extra[1], 0.7]] if b[2]]
    if not bands:
        return 0
    top = max(sum(response(*b, 20 * 1000 ** (i / 160)) for b in bands) for i in range(161))
    return -max(0, top)


def volume_db():
    text = run("pactl", "get-sink-volume", "@DEFAULT_SINK@")
    found = re.search(r"/\s*(-?[\d.]+|-inf) dB", text)
    return float(found[1]) if found else 0


def controls(profile, bypass=False):
    extra = loudness_gain(profile, volume_db()) if profile["loudness"]["on"] else (0, 0)
    spatial, compressor, limiter = profile["spatial"], profile["compressor"], profile["limiter"]
    values = {
        "On": 0 if bypass else 1,
        "Preamp": preamp(profile, extra),
        "Loudness": extra[0], "Loudness treble": extra[1],
        "Spatial": 0 if not spatial["on"] else 2 if spatial["type"] == "crossfeed" else 1,
        "Angle": spatial["angle"], "Room": spatial["room"] / 100, "Crossfeed": spatial["crossfeed"] / 100,
        "Comp": int(compressor["on"]), "Threshold": compressor["threshold"], "Ratio": compressor["ratio"],
        "Knee": compressor["knee"], "Attack": compressor["attack"], "Release": compressor["release"],
        "Makeup": compressor["makeup"],
        "Limiter": int(limiter["on"]), "Ceiling": limiter["ceiling"], "Limiter release": limiter["release"],
    }
    bands = profile["bands"] + [[PEAK, 1000, 0, 1]] * (BANDS - len(profile["bands"])) + all_bands(profile)[-2:]
    for i, (kind, frequency, gain, q) in enumerate(bands, 1):
        values.update({f"Type {i}": kind, f"Freq {i}": frequency, f"Gain {i}": gain, f"Q {i}": q})
    return values


def engine_id():
    node = None
    for line in run("pw-cli", "ls", "Node").splitlines():
        found = re.match(r"\s*id (\d+),", line)
        if found:
            node = found[1]
        elif 'node.name = "magi_dsp.in"' in line:
            return node
    return None


def push(profile, bypass=False, wait=0.0):
    limit = time.monotonic() + wait
    while not (node := engine_id()):
        if time.monotonic() >= limit:
            return False
        time.sleep(0.1)
    values = " ".join(f'"magi:{name}" {float(value):.6f}' for name, value in controls(profile, bypass).items())
    run("pw-cli", "set-param", node, "Props", "{ params = [ " + values + " ] }")
    return True


def running():
    return run("systemctl", "--user", "is-active", SERVICE).strip() in ("active", "activating")


def sync(data=None, output=None):
    """Run the engine only while the default output has its sound settings on."""
    data = data or load()
    profile = profile_of(data, output or default_output())
    if profile["enabled"] and ENGINE.exists():
        if not running():
            run("systemctl", "--user", "start", SERVICE)
        push(profile, wait=4)
    elif running():
        run("systemctl", "--user", "stop", SERVICE)


last_volume = None


def volume_changed():
    """Loudness follows the volume."""
    global last_volume
    profile = profile_of(load(), default_output())
    volume = volume_db()
    # Sending values to the engine is also reported as a change, so compare first.
    if profile["enabled"] and profile["loudness"]["on"] and volume != last_volume:
        push(profile)
    last_volume = volume


def status(output=None):
    data = load()
    output = output or default_output()
    profile = profile_of(data, output)
    extra = loudness_gain(profile, volume_db()) if profile["loudness"]["on"] else (0, 0)
    return {
        "available": ENGINE.exists(), "mode": data["mode"], "output": output, "profile": profile,
        "preamp": round(preamp(profile, extra), 1), "loudness_now": [round(v, 1) for v in extra],
        "presets": list(PRESETS), "own_presets": sorted(data["presets"]),
    }


def parse_equalizer(text):
    """Read "Filter 1: ON PK Fc 105 Hz Gain 5.0 dB Q 0.70" lines."""
    kinds = {"PK": PEAK, "PEQ": PEAK, "LS": LOW, "LSC": LOW, "LSQ": LOW, "HS": HIGH, "HSC": HIGH, "HSQ": HIGH}
    bands = []
    pattern = r"Filter\s*\d*:\s*ON\s+(\w+)\s+Fc\s+([\d.]+)\s*Hz\s+Gain\s+(-?[\d.]+)\s*dB(?:\s+Q\s+([\d.]+))?"
    for kind, frequency, gain, q in re.findall(pattern, text):
        if kind in kinds:
            bands.append([kinds[kind], float(frequency), float(gain), float(q or 0.71)])
    return clean_bands(bands)


def download(url, limit):
    request = urllib.request.Request(url, headers={"User-Agent": "magi-audio"})
    with urllib.request.urlopen(request, timeout=15) as reply:
        return reply.read(limit).decode("utf-8", "replace")


def search(text):
    """The search happens here; only the public index is downloaded, once a month."""
    if not CACHE.exists() or time.time() - CACHE.stat().st_mtime > 30 * 86400:
        try:
            index = download(AUTOEQ + "INDEX.md", 8_000_000)
            CACHE.parent.mkdir(parents=True, exist_ok=True)
            CACHE.write_text(index)
        except OSError:
            if not CACHE.exists():
                return {"error": "offline", "results": []}
    words = text.lower().split()
    results = []
    for name, path, source in re.findall(r"^- \[(.+?)\]\(\./(.+)\) by (.+)$", CACHE.read_text(), re.M):
        if words and all(word in name.lower() for word in words):
            results.append({"name": name, "source": source, "path": path})
    # oratory1990 and crinacle first: consistent, careful measurements.
    results.sort(key=lambda r: (len(r["name"]), not r["source"].startswith(("oratory1990", "crinacle"))))
    return {"results": results[:30]}


def main(args):
    command, value = args[0] if args else "", args[1] if len(args) > 1 else ""
    data = load()
    output = default_output()
    profile = profile_of(data, output)
    extra = {}
    if command == "sync":
        sync(data, output)
        return
    if command == "search":
        print(json.dumps(search(value), ensure_ascii=False))
        return
    if command == "live":
        try:
            changes = json.loads(value)
        except ValueError:
            changes = {}
        push(merge(profile, changes), bool(isinstance(changes, dict) and changes.get("bypass")))
        return
    if command == "set":
        try:
            profile = merge(profile, json.loads(value))
        except ValueError:
            return
    elif command == "mode" and value in ("simple", "pro"):
        data["mode"] = value
    elif command == "preset" and value in PRESETS:
        profile = merge(profile, {"bands": PRESETS[value], "preset": value, "enabled": True})
    elif command == "preset" and value in data["presets"]:
        # A saved preset holds everything but the main switch.
        profile = dict(merge(DEFAULT, data["presets"][value]), enabled=True, preset=value)
    elif command == "save" and value.strip():
        name = value.strip()[:80]
        if name in PRESETS:
            extra["error"] = "reserved"
        else:
            profile["preset"] = name
            data["presets"][name] = {k: v for k, v in profile.items() if k != "enabled"}
    elif command == "delete":
        data["presets"].pop(value, None)
    elif command in ("import", "headphones"):
        try:
            if command == "import":
                name, text = Path(value).stem, Path(value).read_text(errors="replace")[:200_000]
            else:
                name = urllib.parse.unquote(value.rstrip("/").split("/")[-1])
                file = urllib.parse.quote(f"{name} ParametricEQ.txt")
                if ".." in value or "//" in value:
                    raise OSError
                text = download(f"{AUTOEQ}{value}/{file}", 200_000)
            bands = parse_equalizer(text)
        except OSError:
            bands = []
        if bands:
            profile = merge(profile, {"bands": bands, "preset": name.replace(" ParametricEQ", ""), "enabled": True})
        else:
            extra["error"] = "unreadable"
    else:
        print(__doc__.strip())
        raise SystemExit(1)
    if output:
        data["outputs"][output] = profile
    save(data)
    if command != "mode":
        sync(data, output)
    if extra:
        print(json.dumps(extra))
