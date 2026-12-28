// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later
.pragma library

// Pressure levels that cover from about 1500 m to 7500 m.
const LEVELS = [850, 700, 600, 500, 400];
const HOURLY = ["temperature_2m", "apparent_temperature", "relative_humidity_2m", "precipitation", "precipitation_probability", "snowfall",
    "weather_code", "pressure_msl", "cloud_cover", "visibility", "wind_speed_10m", "wind_direction_10m", "wind_gusts_10m", "uv_index", "cape", "freezing_level_height", "is_day"];
const DAILY = ["weather_code", "sunrise", "sunset", "precipitation_sum", "snowfall_sum"];
// On summits above this altitude, wind and temperature come from the free atmosphere: the surface
// values of the model belong to its smoothed terrain, far below, where the wind reads much too calm.
const FREE_AIR = 2000;

function url(p) {
    const h = HOURLY.slice();
    for (const l of LEVELS) for (const v of ["temperature", "wind_speed", "wind_direction", "geopotential_height"]) h.push(v + "_" + l + "hPa");
    return "https://api.open-meteo.com/v1/forecast?latitude=" + p.lat + "&longitude=" + p.lon + (p.elevation > 0 ? "&elevation=" + p.elevation : "")
        + "&hourly=" + h.join(",") + "&daily=" + DAILY.join(",") + "&timezone=auto&forecast_days=8";
}
function key(p) { return p.lat.toFixed(4) + "," + p.lon.toFixed(4) + "," + (p.elevation || 0); }
function distance(a, b) { // km
    const r = Math.PI / 180, x = (b.lon - a.lon) * r * Math.cos((a.lat + b.lat) / 2 * r), y = (b.lat - a.lat) * r;
    return 6371 * Math.sqrt(x * x + y * y);
}
function chill(t, v) { return t <= 10 && v > 4.8 ? 13.12 + 0.6215 * t - 11.37 * Math.pow(v, 0.16) + 0.3965 * t * Math.pow(v, 0.16) : t; }

// Temperature and wind of the free air at an altitude, or null outside the levels.
function freeAir(h, i, alt) {
    for (let k = 0; k + 1 < LEVELS.length; ++k) {
        const a = LEVELS[k] + "hPa", b = LEVELS[k + 1] + "hPa", za = h["geopotential_height_" + a][i], zb = h["geopotential_height_" + b][i];
        if (za === null || zb === null || alt < za || alt > zb) continue;
        const f = (alt - za) / (zb - za), mix = (x, y) => x + (y - x) * f, r = Math.PI / 180;
        const sa = h["wind_speed_" + a][i], sb = h["wind_speed_" + b][i], da = h["wind_direction_" + a][i] * r, db = h["wind_direction_" + b][i] * r;
        const ta = h["temperature_" + a][i], tb = h["temperature_" + b][i];
        if ([sa, sb, da, db, ta, tb].some(x => x === null || isNaN(x))) return null;
        const u = mix(sa * Math.sin(da), sb * Math.sin(db)), v = mix(sa * Math.cos(da), sb * Math.cos(db));
        // The speed is interpolated on its own: averaging opposite directions would hide the wind.
        const wind = mix(sa, sb), temp = mix(ta, tb);
        return { alt: alt, temp: temp, wind: wind, dir: (Math.atan2(u, v) / r + 360) % 360, feels: chill(temp, wind) };
    }
    return null;
}
// Everything known about one hour at the altitude of the place.
function hour(d, i, peak) {
    const h = d.hourly, alt = d.elevation, free = peak && alt >= FREE_AIR ? freeAir(h, i, alt) : null, t = free ? free.temp : h.temperature_2m[i];
    const wind = free ? Math.max(free.wind, h.wind_speed_10m[i]) : h.wind_speed_10m[i];
    const before = i >= 3 ? h.pressure_msl[i - 3] : null;
    return { index: i, time: h.time[i], temp: t, feels: free ? chill(t, wind) : h.apparent_temperature[i], wind: wind, dir: free ? free.dir : h.wind_direction_10m[i],
        gust: Math.max(h.wind_gusts_10m[i], wind), rain: h.precipitation[i], chance: h.precipitation_probability[i], snow: h.snowfall[i], code: h.weather_code[i],
        day: h.is_day[i] === 1, humidity: h.relative_humidity_2m[i], pressure: h.pressure_msl[i], trend: before === null ? 0 : h.pressure_msl[i] - before,
        clouds: h.cloud_cover[i], visibility: h.visibility[i], uv: h.uv_index[i], cape: h.cape[i], freezing: h.freezing_level_height[i] };
}
function prepare(raw, peak) {
    const n = raw.hourly.time.length, hours = [], days = [];
    for (let i = 0; i < n; ++i) hours.push(hour(raw, i, peak));
    for (let k = 0; k < Math.min(7, raw.daily.time.length); ++k) {
        const own = hours.slice(k * 24, k * 24 + 24); if (!own.length) break;
        days.push({ date: raw.daily.time[k], first: k * 24, code: raw.daily.weather_code[k], max: Math.max(...own.map(x => x.temp)), min: Math.min(...own.map(x => x.temp)),
            sunrise: raw.daily.sunrise[k].slice(11), sunset: raw.daily.sunset[k].slice(11), rain: raw.daily.precipitation_sum[k], snow: raw.daily.snowfall_sum[k],
            wind: Math.max(...own.map(x => x.wind)), gust: Math.max(...own.map(x => x.gust)), freezing: Math.min(...own.map(x => x.freezing)) });
    }
    return { elevation: raw.elevation, offset: raw.utc_offset_seconds, raw: raw, hours: hours, days: days, freeAir: !!peak && raw.elevation >= FREE_AIR };
}
function nowIndex(d, ms) {
    const t = new Date(ms + d.offset * 1000).toISOString().slice(0, 13) + ":00", i = d.hours.findIndex(x => x.time === t);
    return i < 0 ? 0 : i;
}
// Altitudes for the table: round thousands plus the place itself, highest first.
function profile(d, i) {
    const alts = [6000, 5000, 4000, 3000, 2000].filter(a => Math.abs(a - d.elevation) > 250 || !d.freeAir);
    if (d.freeAir) alts.push(Math.round(d.elevation));
    return alts.sort((a, b) => b - a).map(a => { const r = freeAir(d.raw.hourly, i, a); if (r) r.here = d.freeAir && a === Math.round(d.elevation); return r; }).filter(r => r);
}
// What deserves attention between two hours, one entry per kind, in order of appearance.
function warnings(d, from, to) {
    const out = [], hs = d.hours.slice(from, to), add = (kind, list, value) => { if (list.length) out.push({ kind: kind, index: list[0].index, value: value }); };
    add("storm", hs.filter(x => x.code >= 95 || x.cape >= 1000), 0);
    const windy = hs.filter(x => x.gust >= 60); add("wind", windy, Math.max(0, ...windy.map(x => x.gust)));
    const snow = hs.reduce((s, x) => s + x.snow, 0), rain = hs.reduce((s, x) => s + x.rain, 0);
    if (snow >= 5) add("snow", hs.filter(x => x.snow > 0), snow);
    if (rain >= 15 && snow < 5) add("rain", hs.filter(x => x.rain > 0), rain);
    const cold = hs.filter(x => x.feels <= -20); add("cold", cold, Math.min(0, ...cold.map(x => x.feels)));
    for (let k = 12; k < hs.length; ++k) if (hs[k - 12].freezing - hs[k].freezing >= 1200) { add("drop", [hs[k]], hs[k - 12].freezing - hs[k].freezing); break; }
    return out.sort((a, b) => a.index - b.index);
}
function icon(code, day) {
    const n = day ? "" : "-night";
    if (code <= 1) return "weather-clear" + n;
    if (code === 2) return "weather-few-clouds" + n;
    if (code === 3) return "weather-overcast";
    if (code <= 48) return "weather-fog";
    if (code <= 57) return "weather-showers-scattered" + n;
    if (code === 66 || code === 67) return "weather-freezing-rain";
    if (code <= 65 || code >= 80 && code <= 82) return "weather-showers" + n;
    if (code <= 77 || code === 85 || code === 86) return "weather-snow";
    return "weather-storm" + n;
}
// Clean axis ticks that enclose the values.
function axis(lo, hi, count, least) {
    if (hi - lo < least) { const m = (hi + lo) / 2; lo = lo === 0 ? 0 : m - least / 2; hi = lo + least; }
    const raw = (hi - lo) / count, p = Math.pow(10, Math.floor(Math.log(raw) / Math.LN10)), step = [1, 2, 2.5, 5, 10].map(x => x * p).find(x => x >= raw - 1e-9);
    const a = Math.floor(lo / step + 1e-9) * step, out = []; for (let v = a; v < hi + step - 1e-9; v += step) out.push(Math.round(v * 100) / 100);
    return out;
}
function moon(ms) { // illuminated fraction and whether it grows
    const age = ((ms / 86400000 - 10962.76) % 29.530588 + 29.530588) % 29.530588; // new moon of 2000-01-06 18:14 UTC
    return { lit: (1 - Math.cos(age / 29.530588 * 2 * Math.PI)) / 2, growing: age < 14.765 };
}
