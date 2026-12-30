// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The audio engine of Magi, a LADSPA plugin that PipeWire's filter-chain loads:
// preamp, parametric equalizer, loudness, spatial audio, compressor, true-peak limiter.
// Samples come in and go out as 32-bit floats; everything inside is double precision,
// except the head-related filters.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <vector>
#include "hrtf.h"
extern "C" {
typedef float LADSPA_Data; typedef void *LADSPA_Handle;
struct LADSPA_PortRangeHint { int HintDescriptor; float LowerBound, UpperBound; };
struct LADSPA_Descriptor {
    unsigned long UniqueID; const char *Label; int Properties; const char *Name, *Maker, *Copyright; unsigned long PortCount;
    const int *PortDescriptors; const char *const *PortNames; const LADSPA_PortRangeHint *PortRangeHints; void *ImplementationData;
    LADSPA_Handle (*instantiate)(const LADSPA_Descriptor *, unsigned long); void (*connect_port)(LADSPA_Handle, unsigned long, float *);
    void (*activate)(LADSPA_Handle); void (*run)(LADSPA_Handle, unsigned long); void (*run_adding)(LADSPA_Handle, unsigned long);
    void (*set_run_adding_gain)(LADSPA_Handle, float); void (*deactivate)(LADSPA_Handle); void (*cleanup)(LADSPA_Handle);
};
}
constexpr int BANDS = 12, FIXED = 4 + 20, PORTS = FIXED + BANDS * 4;
enum { InL, InR, OutL, OutR, On, Pre, Loud, Treble, Spatial, Angle, Room, Cross, CompOn, Thr, Ratio, Knee, Att, Rel, Makeup, LimOn, Ceil, LimRel, Reduction, Latency, Band0 };
struct Range { float lo, hi; int hint; }; // range and default of each control; without them PipeWire starts at 1.7e38
static Range range(int i) {
    static const Range f[] = {{0, 1, 0x200}, {-24, 12, 0x200}, {0, 12, 0x200}, {0, 8, 0x200}, {0, 2, 0x200}, {22, 60, 0x80}, {0, 1, 0x200}, {0, 1, 0x200}, {0, 1, 0x200}, {-60, 0, 0x200}, {1, 20, 0x240}, {0, 18, 0x80}, {.1f, 200, 0x80}, {5, 2000, 0x280}, {0, 24, 0x200}, {0, 1, 0x200}, {-12, 0, 0x200}, {10, 1000, 0x80}};
    static const Range b[] = {{0, 4, 0x200}, {10, 24000, 0x2c0}, {-24, 24, 0x200}, {.1f, 20, 0x240}};
    return i < On || i == Reduction || i == Latency ? Range{0, 0, 0} : i < Band0 ? f[i - On] : b[(i - Band0) % 4];
}
static double db(double x) { return std::pow(10., x / 20); }
struct Svf { // Zavalishin/Simper state variable filter: stable while its controls move
    double a1 = 1, a2 = 0, a3 = 0, m0 = 1, m1 = 0, m2 = 0, s1[2]{}, s2[2]{};
    void set(int type, double f, double g, double q, double fs) {
        const double A = std::pow(10., g / 40); double w = std::tan(M_PI * std::min(f, fs * .49) / fs), k = 1 / q;
        if (type == 0) { k = 1 / (q * A); m0 = 1; m1 = k * (A * A - 1); m2 = 0; }
        else if (type == 1) { w /= std::sqrt(A); m0 = 1; m1 = k * (A - 1); m2 = A * A - 1; }
        else if (type == 2) { w *= std::sqrt(A); m0 = A * A; m1 = k * (1 - A) * A; m2 = 1 - A * A; }
        else if (type == 3) { m0 = 1; m1 = -k; m2 = -1; } // high-pass
        else { m0 = 0; m1 = 0; m2 = 1; }                    // low-pass
        a1 = 1 / (1 + w * (w + k)); a2 = w * a1; a3 = w * a2;
    }
    double run(double x, int c) {
        const double v3 = x - s2[c], v1 = a1 * s1[c] + a2 * v3, v2 = s2[c] + a2 * s1[c] + a3 * v3;
        s1[c] = 2 * v1 - s1[c]; s2[c] = 2 * v2 - s2[c]; return m0 * x + m1 * v1 + m2 * v2;
    }
};
// Direct convolution: no latency, and AVX2 where the processor has it
__attribute__((target_clones("arch=x86-64-v3", "default"), optimize("fast-math"))) static float fir2(const float *a, const float *x, int n) { float s = 0; for (int i = 0; i < n; ++i) s += a[i] * x[i]; return s; }
struct Space { // two virtual speakers (HRTF) and the first reflections of a room
    static constexpr int REF = 6; double fs; int n, size; std::vector<float> ir[HA][2], now[2], to[2], x[2]; int pos = 0; double ang = -1, room = 0, mix = 0, goal = 0; int fade = 0;
    struct Tap { int d[2]; float g[2]; } tap[2][REF]; double lp[2]{}, a;
    explicit Space(double r) : fs(r), n(int(std::ceil(HN * r / 48000)) + 3 & ~3), size(1 << int(std::ceil(std::log2(r * .04 + n)))) {
        const double k = 48000 / r, c = std::min(1., 1 / k); // resample the filters to the output rate
        for (int q = 0; q < HA; ++q) for (int e = 0; e < 2; ++e) { ir[q][e].assign(n, 0); for (int i = 0; i < n; ++i) { double s = 0; const double t = i * k; for (int j = std::max(0, int(t) - 24); j < std::min(HN, int(t) + 25); ++j) { const double u = t - j, w = .5 + .5 * std::cos(M_PI * u / 25); s += HRTF[q][e][j] * w * (std::fabs(u) < 1e-9 ? c : std::sin(M_PI * u * c) / (M_PI * u)); } ir[q][e][n - 1 - i] = float(s * k); } }
        for (auto &b : x) b.assign(size * 2, 0); for (int e = 0; e < 2; ++e) now[e] = to[e] = ir[1][e];
        static const double ms[REF] = {4.3, 7.9, 11.7, 16.1, 21.4, 27.3}, az[REF] = {-52, 68, -96, 118, -142, 160}, g[REF] = {.42, .36, .30, .25, .20, .16}; a = std::exp(-2 * M_PI * 5200 / r);
        for (int c2 = 0; c2 < 2; ++c2) for (int i = 0; i < REF; ++i) { const double s = std::sin(az[i] * M_PI / 180) * (c2 ? 1 : -1); for (int e = 0; e < 2; ++e) { const double near = e ? s : -s; tap[c2][i].d[e] = int((ms[i] * (c2 ? 1.07 : 1) - .33 * near) * r / 1000); tap[c2][i].g[e] = float(g[i] * std::pow(10., 3.5 * near / 20)); } }
    }
    void clear() { for (auto &b : x) std::fill(b.begin(), b.end(), 0.f); lp[0] = lp[1] = 0; mix = 0; }
    void angle(double t) { if (t == ang) return; int q = 0; while (q < HA - 2 && t > HANG[q + 1]) ++q; const float f = float(std::clamp((t - HANG[q]) / (HANG[q + 1] - HANG[q]), 0., 1.)); for (int e = 0; e < 2; ++e) for (int i = 0; i < n; ++i) to[e][i] = ir[q][e][i] * (1 - f) + ir[q + 1][e][i] * f; if (ang < 0) now[0] = to[0], now[1] = to[1]; else fade = 2000; ang = t; }
    void glide() { if (!fade) return; --fade; for (int e = 0; e < 2; ++e) for (int i = 0; i < n; ++i) now[e][i] += (to[e][i] - now[e][i]) * .004f; if (!fade) now[0] = to[0], now[1] = to[1]; }
    void run(double *y) {
        mix += (goal - mix) * .0025;
        pos = (pos + 1) & (size - 1); for (int c = 0; c < 2; ++c) x[c][pos] = x[c][pos + size] = float(y[c]); // kept full while off, so switching on does not click
        if (goal == 0 && mix < 1e-5) { mix = 0; lp[0] = lp[1] = 0; return; }
        const float *l = &x[0][pos + size - n + 1], *r = &x[1][pos + size - n + 1]; double o[2] = {fir2(now[0].data(), l, n) + fir2(now[1].data(), r, n), fir2(now[1].data(), l, n) + fir2(now[0].data(), r, n)};
        if (room > .001) { const double k = 1 / std::sqrt(1 + .6 * room * room); for (int e = 0; e < 2; ++e) { double s = 0; for (int c = 0; c < 2; ++c) for (const Tap &t : tap[c]) s += t.g[e] * x[c][pos + size - t.d[e]]; lp[e] = s + a * (lp[e] - s); o[e] = (o[e] + room * lp[e]) * k; } }
        for (int c = 0; c < 2; ++c) y[c] += (o[c] - y[c]) * mix;
    }
};
struct Dsp {
    double fs; float *p[PORTS]{}; Svf eq[BANDS], lo, hi, xf; double cur[BANDS][3]{}; bool fresh = true;
    double env = 0, pre = 1, curLoud = 0; int look; std::vector<double> dl[2], fir; double hist[2][32]{}; int hp = 0; size_t w = 0;
    std::vector<double> want, box; double gr = 1, sum = 0; // limiter
    Space sp; double curTreble = 0, cf = 0;
    explicit Dsp(double r) : fs(r), sp(r) {
        look = std::max(8, int(r * .001)); for (auto &d : dl) d.assign(2 * look + 16, 0); want.assign(look + 1, 1); box.assign(look, 1); sum = look;
        fir.resize(4 * 32); // 4x polyphase oversampling, to see the peaks between samples
        for (int i = 0; i < 128; ++i) { const double t = (i - 63.5) / 4, s = std::sin(M_PI * t) / (M_PI * t), n = i / 127.;
            fir[i] = s * (.54 - .46 * std::cos(2 * M_PI * n)); }
        xf.set(4, 700, 0, .5, r);
    }
    double v(int i) const { const Range r = range(i); const float x = p[i] ? *p[i] : 0; return std::isfinite(x) ? std::clamp(x, r.lo, r.hi) : std::clamp(0.f, r.lo, r.hi); }
    void reset() {
        for (auto &b : eq) for (int c = 0; c < 2; ++c) b.s1[c] = b.s2[c] = 0;
        for (Svf *b : {&lo, &hi, &xf}) for (int c = 0; c < 2; ++c) b->s1[c] = b->s2[c] = 0;
        for (auto &d : dl) std::fill(d.begin(), d.end(), 0.);
        for (auto &h : hist) std::fill(h, h + 32, 0.);
        std::fill(want.begin(), want.end(), 1.); std::fill(box.begin(), box.end(), 1.); sum = look; gr = 1; env = 0; sp.clear();
    }
    void run(unsigned long n) {
        *p[Latency] = v(LimOn) > .5 && v(On) > .5 ? 2 * look + 15 : 0;
        if (v(On) < .5) { for (int c = 0; c < 2; ++c) if (p[InL + c] != p[OutL + c]) std::memmove(p[OutL + c], p[InL + c], n * sizeof(float)); *p[Reduction] = 0; fresh = true; return; }
        const double thr = v(Thr), slope = 1 - 1 / std::max(1., v(Ratio)), knee = std::max(.01, v(Knee)), at = std::exp(-1 / (fs * std::max(.05, v(Att)) / 1000)),
                     re = std::exp(-1 / (fs * std::max(1., v(Rel)) / 1000)), mk = db(v(Makeup)), ceil = db(v(Ceil) - .15), lrel = std::exp(-1 / (fs * v(LimRel) / 1000)); const int mode = int(v(Spatial) + .5); double x = 0;
        double worst = 0; bool used[BANDS];
        for (unsigned long i = 0; i < n; ++i) {
            if (i % 8 == 0) { // controls glide, so they do not click
                const double s = fresh ? 1 : .02; pre += (db(v(Pre)) - pre) * s; curLoud += (v(Loud) - curLoud) * s; curTreble += (v(Treble) - curTreble) * s;  sp.goal = mode == 1; if (fresh) sp.mix = sp.goal; sp.room += (v(Room) - sp.room) * s; if (i % 32 == 0) sp.angle(v(Angle)); sp.glide();
                for (int b = 0; b < BANDS; ++b) { const double f = v(Band0 + b * 4 + 1), g = v(Band0 + b * 4 + 2), q = v(Band0 + b * 4 + 3), t[3] = {std::log(std::max(10., f)), g, std::log(std::max(.1, q))};
                    for (int j = 0; j < 3; ++j) cur[b][j] += (t[j] - cur[b][j]) * s;
                    const int ty = int(v(Band0 + b * 4)); used[b] = ty >= 3 || std::fabs(cur[b][1]) > .005; eq[b].set(ty, std::exp(cur[b][0]), cur[b][1], std::exp(cur[b][2]), fs); }
                lo.set(1, 105, curLoud, .6, fs); hi.set(2, 9000, curTreble, .7, fs); fresh = false;
            }
            double y[2];
            for (int c = 0; c < 2; ++c) { double s = p[InL + c][i] * pre; for (int b = 0; b < BANDS; ++b) if (used[b]) s = eq[b].run(s, c);
                if (curLoud + curTreble > .01) s = hi.run(lo.run(s, c), c);
                y[c] = s; }
            sp.run(y); x = cf += ((mode == 2 ? v(Cross) : 0) - cf) * (fresh ? 1 : .0025);
            if (x > .001) { const double l = xf.run(y[0], 0), r = xf.run(y[1], 1), k = 1 / (1 + x); const double a = (y[0] + x * r) * k, b = (y[1] + x * l) * k; y[0] = a; y[1] = b; }
            if (v(CompOn) > .5) { const double lv = 20 * std::log10(std::max(1e-9, std::max(std::fabs(y[0]), std::fabs(y[1])))), o = lv - thr;
                const double g = o < -knee / 2 ? 0 : o > knee / 2 ? slope * o : slope * (o + knee / 2) * (o + knee / 2) / (2 * knee);
                env = g > env ? at * env + (1 - at) * g : re * env + (1 - re) * g; const double k = db(-env) * mk; y[0] *= k; y[1] *= k; worst = std::max(worst, env); }
            if (v(LimOn) > .5) {
                double pk = 0; hp = (hp + 31) % 32;
                for (int c = 0; c < 2; ++c) { hist[c][hp] = y[c]; pk = std::max(pk, std::fabs(y[c]));
                    for (int f = 0; f < 4; ++f) { double s = 0; for (int k = 0; k < 32; ++k) s += hist[c][(hp + k) % 32] * fir[k * 4 + f]; pk = std::max(pk, std::fabs(s)); } }
                want[w % want.size()] = pk > ceil ? ceil / pk : 1; const double m = *std::min_element(want.begin(), want.end());
                gr = m < gr ? m : m + (gr - m) * lrel; // minimum of the window, then its average: arrives just in time, without steps
                sum += gr - box[w % look]; box[w % look] = gr; const double k = std::min(1., sum / look);
                const size_t L = dl[0].size(); for (int c = 0; c < 2; ++c) { dl[c][w % L] = y[c]; y[c] = dl[c][(w + 1) % L] * k; }
                ++w; worst = std::max(worst, -20 * std::log10(k));
            }
            if (!std::isfinite(y[0] + y[1])) { reset(); y[0] = y[1] = 0; } // never send an invalid sample to the speakers
            p[OutL][i] = float(y[0]); p[OutR][i] = float(y[1]);
        }
        *p[Reduction] = float(worst);
    }
};
static char names[PORTS][24]; static const char *np[PORTS]; static int pd[PORTS]; static LADSPA_PortRangeHint ph[PORTS];
extern "C" const LADSPA_Descriptor *ladspa_descriptor(unsigned long i) {
    static LADSPA_Descriptor d;
    if (i) return nullptr;
    static const char *f[] = {"In L", "In R", "Out L", "Out R", "On", "Preamp", "Loudness", "Loudness treble", "Spatial", "Angle", "Room", "Crossfeed", "Comp", "Threshold", "Ratio", "Knee", "Attack", "Release", "Makeup", "Limiter", "Ceiling", "Limiter release", "Reduction", "latency"};
    for (int k = 0; k < PORTS; ++k) { if (k < FIXED) std::strcpy(names[k], f[k]); else { static const char *t[] = {"Type", "Freq", "Gain", "Q"}; std::snprintf(names[k], 24, "%s %d", t[(k - FIXED) % 4], (k - FIXED) / 4 + 1); }
        np[k] = names[k]; pd[k] = k < 2 ? 1 | 8 : k < 4 ? 2 | 8 : (k == Reduction || k == Latency) ? 2 | 4 : 1 | 4;
        const Range g = range(k); if (g.hint) ph[k] = {1 | 2 | g.hint, g.lo, g.hi}; }
    d = {0x4d41, "magi_dsp", 4, "Magi DSP", "Sofía Amaro", "GPL-2.0-or-later", PORTS, pd, np, ph, nullptr,
         [](const LADSPA_Descriptor *, unsigned long r) -> void * { return new Dsp(double(r)); }, [](void *h, unsigned long k, float *x) { static_cast<Dsp *>(h)->p[k] = x; }, nullptr,
         [](void *h, unsigned long n) { static_cast<Dsp *>(h)->run(n); }, nullptr, nullptr, nullptr, [](void *h) { delete static_cast<Dsp *>(h); }};
    return &d;
}
