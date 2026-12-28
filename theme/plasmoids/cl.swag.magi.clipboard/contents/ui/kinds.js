// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later
.pragma library

const KNOWN = /(\bsk-[\w-]{16,}|\bgh[pousr]_\w{20,}|\bxox[abeprs]-[\w-]{10,}|\bAKIA[0-9A-Z]{16}\b|\bAIza[\w-]{30,}|\beyJ[\w-]{10,}\.[\w-]{10,}\.[\w-]*|\bglpat-[\w-]{16,}|\b\w+_pat_[\w-]{16,}|\bsb[ps]_[\w-]{20,}|\bre_\w{20,}|\bwhsec_\w{16,}|\b[srp]k_(live|test)_\w{16,}|-----BEGIN [A-Z ]*PRIVATE KEY)/;

function entropy(s) { const n = {}; for (const c of s) n[c] = (n[c] || 0) + 1; return -Object.values(n).reduce((a, k) => a + k / s.length * Math.log(k / s.length) / Math.LN2, 0); }
// Known key formats, or a single long word that mixes cases and digits at random.
function secret(t) {
    if (KNOWN.test(t)) return true;
    return t.length >= 24 && t.length <= 400 && !/[\s\/\\@]/.test(t) && !/^https?:/.test(t) && !/\.\w{2,4}$/.test(t) && /[a-z]/.test(t) && /[A-Z]/.test(t) && (t.match(/\d+/g) || []).length > 1 && entropy(t) > 4;
}
function mask(t) { const m = /^[A-Za-z]+(?:[_-](?:pat|live|test|v\d|ant|proj)(?=[_-]))?[_-]/.exec(t); return (m && m[0].length < 16 ? m[0] : "") + "••••••••••••"; }
function code(t) {
    const lines = t.split("\n").filter(l => l.trim()); if (/^\s*(<\?xml|<!doctype|<svg|<html|#!\/)/i.test(t) || /^\s*[{[][\s\S]*[}\]]\s*$/.test(t) && /[:,]/.test(t) && lines.length > 1) return true;
    const hits = lines.filter(l => /[;{}]\s*$|=>|^\s*(import|export|const|let|var|function|def|class|return|if|for|from|SELECT|sudo|git|npm|cd|curl|python3?|\$|#include)\b|^\s*<\/?\w+|^\s*(\/\/|\/\*)/.test(l)).length;
    return lines.length > 1 ? hits / lines.length >= 0.4 : /^\s*(sudo|git|npm|npx|curl|systemctl|dnf|python3?|SELECT|const|import) \S/.test(t);
}
// What an entry is, with a clean title. `type` is Klipper's: 2 text, 4 image, 8 files.
function read(text, type) {
    const t = (text || "").trim(), lines = t.split("\n"), first = (lines.find(l => /[\p{L}\p{N}]/u.test(l)) || lines[0] || "").trim().replace(/\s+/g, " ");
    if (type === 4) return { kind: "picture", title: "", detail: t.replace(/^▨\s*/, "").replace("x", " × ") };
    if (type === 8) { const f = t.split(/\s+(?=file:|\/)/).map(x => { try { return decodeURIComponent(x.replace(/^file:\/\//, "")) } catch (e) { return x } }); return { kind: "file", title: f.map(x => x.replace(/\/$/, "").split("/").pop()).join(", "), detail: f[0].replace(/\/[^\/]*\/?$/, "") || "/", url: "file://" + encodeURI(f[0]), count: f.length }; }
    if (secret(t)) return { kind: "key", title: mask(t), detail: "" };
    if (/^https?:\/\/\S+$/i.test(t)) { const m = /^https?:\/\/(?:www\.)?([^\/?#]+)([^?#]*)/i.exec(t); let path = m[2]; try { path = decodeURIComponent(path) } catch (e) {} return { kind: "link", title: m[1], detail: path.replace(/^\/|\/$/g, ""), url: t }; }
    if (/^[\w.+-]+@[\w-]+(\.[\w-]+)+$/.test(t)) return { kind: "at", title: t, detail: "", url: "mailto:" + t };
    if (/^#([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(t)) return { kind: "color", title: t, detail: "", color: t.length === 9 ? "#" + t.slice(7) + t.slice(1, 7) : t };
    if (/^(~|file:\/)?\/[^\n]*$/.test(t) && t.split("/").length > 2 && t.length < 400) { const p = t.replace(/^file:\/\//, "").replace(/\/$/, ""); return { kind: "file", title: p.split("/").pop(), detail: p.replace(/\/[^\/]*$/, "") || "/", path: p, count: 1 }; }
    return { kind: code(t) ? "code" : "text", title: first, detail: "", lines: lines.length, chars: t.length };
}
const GROUPS = { text: ["text", "at", "color", "key"], link: ["link"], picture: ["picture"], code: ["code"], file: ["file"] };
function inGroup(kind, group) { return !group || GROUPS[group].includes(kind); }
