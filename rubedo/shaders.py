"""The GLSL every effect and transition starts with."""

LIBRARY = r"""
#define PI 3.14159265359
#define TAU 6.28318530718
float sat(float x) { return clamp(x, 0.0, 1.0); }
vec3 sat(vec3 x) { return clamp(x, 0.0, 1.0); }
float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, s, -s, c); }
float hash11(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }
float hash21(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec2 hash22(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy); }
float hash31(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}
float noise3(vec3 p) {
    vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash31(i), hash31(i + vec3(1,0,0)), f.x), mix(hash31(i + vec3(0,1,0)), hash31(i + vec3(1,1,0)), f.x), f.y),
               mix(mix(hash31(i + vec3(0,0,1)), hash31(i + vec3(1,0,1)), f.x), mix(hash31(i + vec3(0,1,1)), hash31(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { v += a * noise(p); p = p * 2.03 + 17.1; a *= 0.5; } return v / 0.96875; }
float fbm3(vec3 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * noise3(p); p = p * 2.02 + 11.7; a *= 0.5; } return v / 0.9375; }
// noise around a circle: angle a, k features per radian, y along the radius. No seam.
float anoise(float a, float k, float y) { return noise3(vec3(cos(a) * k, sin(a) * k, y)); }
float afbm(float a, float k, float y) { return fbm3(vec3(cos(a) * k, sin(a) * k, y)); }
// x: distance to the nearest point, y: to the second, z: id of the nearest
vec3 voronoi(vec2 p, float t) {
    vec2 n = floor(p), f = fract(p); float d1 = 8.0, d2 = 8.0, id = 0.0;
    for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
        vec2 g = vec2(i, j), o = 0.5 + 0.45 * sin(t + TAU * hash22(n + g));
        float d = length(g + o - f);
        if (d < d1) { d2 = d1; d1 = d; id = hash21(n + g); } else if (d < d2) d2 = d;
    }
    return vec3(d1, d2, id);
}
vec3 rgb2hsv(vec3 c) {
    vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0), p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g)),
         q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
    float d = q.x - min(q.w, q.y), e = 1.0e-10;
    return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}
vec3 hsv2rgb(vec3 c) { vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0); return c.z * mix(vec3(1.0), sat(p - 1.0), c.y); }
vec3 screen(vec3 a, vec3 b) { return 1.0 - (1.0 - a) * (1.0 - sat(b)); }
vec3 overlay(vec3 a, vec3 b) { return mix(2.0 * a * b, 1.0 - 2.0 * (1.0 - a) * (1.0 - b), step(0.5, a)); }
// A jigsaw cut of n pieces, p in piece sizes. Returns (piece column, piece row, distance to the cut).
vec3 jigsaw(vec2 p, vec2 n) {
    vec2 cell = clamp(floor(p), vec2(0.0), n - 1.0), f = p - cell, id = cell;
    float best = 9.0;
    for (int e = 0; e < 4; e++) {
        vec2 step_ = e == 0 ? vec2(-1.0, 0.0) : e == 1 ? vec2(1.0, 0.0) : e == 2 ? vec2(0.0, -1.0) : vec2(0.0, 1.0);
        vec2 other = cell + step_;
        if (other.x < 0.0 || other.y < 0.0 || other.x > n.x - 0.5 || other.y > n.y - 0.5) continue;
        vec2 low = min(cell, other);
        float way = hash21(low * 7.31 + (e < 2 ? 3.1 : 17.7)) > 0.5 ? 1.0 : -1.0;        // which side sticks out
        float u = e < 2 ? f.y : f.x, v = e == 0 ? f.x : e == 1 ? 1.0 - f.x : e == 2 ? f.y : 1.0 - f.y;
        bool from_other = (way > 0.0) == (e == 0 || e == 2);
        float w = from_other ? v : -v;
        float bulb = min(length(vec2(u - 0.5, w - 0.17)) - 0.14, max(abs(u - 0.5) - 0.075, max(w - 0.16, -0.12 - w)));
        float s = min(w, bulb);
        best = min(best, abs(s));
        if (from_other && bulb < 0.0) id = other;
    }
    float frame = min(min(p.x, n.x - p.x), min(p.y, n.y - p.y));
    return vec3(id, min(best, max(frame, 0.0)));
}
"""

SAMPLING = r"""
vec2 mirrored(vec2 uv) { return 1.0 - abs(mod(uv, 2.0) - 1.0); }
vec3 tex(vec2 uv) { return texture(u_image, uv).rgb; }
vec3 src(vec2 uv) { return texture(u_image, mirrored(uv)).rgb; }
vec3 orig(vec2 uv) { return texture(u_original, uv).rgb; }
float aspect() { return u_res.x / u_res.y; }
// position relative to a centre, in units of the picture height
vec2 rel(vec2 uv, vec2 c) { return (uv - c) * vec2(aspect(), 1.0); }
vec2 unrel(vec2 p, vec2 c) { return p / vec2(aspect(), 1.0) + c; }
// energy painted on the picture (1 everywhere when nothing was painted and fallback is 1)
float energy(vec2 uv, float fallback) { return u_has_field == 1 ? texture(u_field, uv).b : fallback; }
vec2 flow(vec2 uv) { return u_has_field == 1 ? texture(u_field, uv).rg : vec2(0.0); }
// one direction of a gaussian blur, radius in pixels
vec3 blur_line(vec2 uv, vec2 dir, float radius) {
    if (radius < 0.5) return tex(uv);
    float n = min(ceil(radius * 2.5), 64.0), stepsize = radius * 2.5 / n, total = 1.0;
    vec3 sum = tex(uv);
    for (float i = 1.0; i <= n; i += 1.0) {
        float x = i * stepsize, w = exp(-x * x / (2.0 * radius * radius));
        vec2 o = dir * x / u_res;
        sum += w * (tex(uv + o) + tex(uv - o));
        total += 2.0 * w;
    }
    return sum / total;
}
// cheap wide blur in one pass (golden angle disc)
vec3 blur_disc(vec2 uv, float radius) {
    if (radius < 0.5) return tex(uv);
    vec3 sum = vec3(0.0); float total = 0.0, a = hash21(uv * u_res) * TAU;
    for (int i = 0; i < 40; i++) {
        float r = sqrt((float(i) + 0.5) / 40.0), t = float(i) * 2.39996323 + a, w = 1.0 - r * 0.6;
        sum += w * src(uv + vec2(cos(t), sin(t)) * r * radius / u_res); total += w;
    }
    return sum / total;
}
"""

SPRITES = r"""
float sd_heart(vec2 p) {
    p.y = -p.y * 1.15 + 0.55; p.x = abs(p.x) * 1.15;
    if (p.y + p.x > 1.0) return sqrt(dot(p - vec2(0.25, 0.75), p - vec2(0.25, 0.75))) - sqrt(2.0) / 4.0;
    return sqrt(min(dot(p - vec2(0.0, 1.0), p - vec2(0.0, 1.0)), dot(p - 0.5 * max(p.x + p.y, 0.0), p - 0.5 * max(p.x + p.y, 0.0)))) * sign(p.x - p.y);
}
float sd_maple(vec2 p) {
    p.x = abs(p.x);
    vec2 v[15] = vec2[](vec2(0.0, -1.0), vec2(0.17, -0.63), vec2(0.34, -0.72), vec2(0.29, -0.23), vec2(0.62, -0.55), vec2(0.68, -0.37), vec2(0.98, -0.43),
        vec2(0.83, -0.05), vec2(0.96, 0.06), vec2(0.45, 0.45), vec2(0.52, 0.66), vec2(0.06, 0.58), vec2(0.06, 1.0), vec2(0.0, 1.0), vec2(0.0, -1.0));
    float d = 1e6; bool inside = false;
    for (int i = 0; i < 13; i++) {
        vec2 a = v[i], b = v[i + 1], e = b - a, w = p - a;
        d = min(d, length(w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0)));
        if ((a.y > p.y) != (b.y > p.y) && p.x < a.x + e.x * (p.y - a.y) / e.y) inside = !inside;
    }
    return inside ? -d : d;
}
float petals(vec2 p, float n, float len, float width) {
    float a = atan(p.y, p.x), r = length(p), k = TAU / n;
    a = mod(a + k * 0.5, k) - k * 0.5;
    vec2 q = vec2(cos(a), sin(a)) * r;
    return length((q - vec2(len * 0.5, 0.0)) / vec2(len * 0.5, width)) - 1.0;
}
// A rose seen from above: rings of cupped petals closing in to a tight bud, two leaves behind.
vec3 rose(vec2 p, float px, float seed) {
    float cover = 0.0, leaf = 0.0, shade = 1.0, aa = max(px, 0.001);
    for (int i = 0; i < 2; i++) {                                   // leaves: pointed ovals
        vec2 q = rot(seed * 6.0 + float(i) * 2.5) * p - vec2(0.82, 0.0);
        float d = max(length(q - vec2(0.0, 0.34)), length(q + vec2(0.0, 0.34))) - 0.52;
        float a = sat(0.5 - d / aa);
        if (a > cover) { cover = a; leaf = 1.0; shade = 0.72 + 0.32 * smoothstep(0.0, 0.05, abs(q.y)); }
    }
    float radius[4] = float[](0.86, 0.66, 0.47, 0.3);
    for (int ring = 0; ring < 4; ring++) {
        float R = radius[ring]; int n = ring < 2 ? 5 : 3;
        float turn = seed * 6.0 + float(ring) * 0.74;
        for (int i = 0; i < 5; i++) {
            if (i >= n) break;
            float a = turn + float(i) * TAU / float(n);
            vec2 centre = vec2(cos(a), sin(a)) * R * 0.42;
            vec2 q = p - centre;
            float out_ = dot(q, vec2(cos(a), sin(a))), side = dot(q, vec2(-sin(a), cos(a)));
            float d = length(vec2(out_ * 1.12, side * 0.92)) - R * 0.6 - 0.025 * R * sin(side / R * 11.0 + seed * 20.0) * step(0.0, out_);
            float alpha = sat(0.5 - d / aa);
            if (alpha <= 0.0) continue;
            float depth = sat(-d / (R * 0.6));                        // 0 at the rim
            float petal = 0.56 + 0.5 * smoothstep(-0.55, 0.9, out_ / R) ;
            petal += 0.42 * exp(-depth * 11.0) * step(0.0, out_);    // light catches the curled edge
            petal -= 0.22 * exp(-abs(depth - 0.2) * 9.0) * step(0.0, out_);
            petal *= 1.0 - 0.045 * float(ring);
            shade = mix(shade, petal, alpha); leaf *= 1.0 - alpha; cover = max(cover, alpha);
        }
    }
    float r = length(p);
    if (r < 0.19) {                                                   // the bud: a tight spiral
        float a = atan(p.y, p.x);
        float s = sin(a + r * 38.0 + seed * 6.0);
        float alpha = sat((0.19 - r) / 0.04);
        shade = mix(shade, 0.5 + 0.55 * smoothstep(-0.5, 0.7, s), alpha); leaf *= 1.0 - alpha;
    }
    return vec3(cover, leaf, shade);
}
// Simple shapes of about radius 1 (y points down), shared by the effects that offer a choice of shape.
// 0 diamond, 1 triangle, 2 pentagon, 3 plus, 4 moon, 5 bolt, 6 flower, 7 infinity, 8 cloud, 9 cat, 10 eye,
// 11 music note, 12 paw, 13 clover, 14 drop, 15 octagon, 16 ring
float shape_poly(vec2 p, float n, float r) { float a = atan(p.x, -p.y), k = TAU / n; return cos(floor(0.5 + a / k) * k - a) * length(p) - r; }
float shape_seg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; return length(pa - ba * sat(dot(pa, ba) / dot(ba, ba))); }
float shape_sd(int k, vec2 p) {
    if (k == 0) return (abs(p.x) * 1.3 + abs(p.y) - 1.05) * 0.62;
    if (k == 1) return shape_poly(p - vec2(0.0, 0.2), 3.0, 0.55);
    if (k == 2) return shape_poly(p, 5.0, 0.85);
    if (k == 3) return max(min(abs(p.x), abs(p.y)) - 0.32, max(abs(p.x), abs(p.y)) - 0.95);
    if (k == 4) return max(length(p) - 0.95, 0.82 - length(p - vec2(0.48, -0.3)));
    if (k == 5) {
        vec2 v[6] = vec2[](vec2(0.2, -1.0), vec2(-0.55, 0.12), vec2(-0.05, 0.12), vec2(-0.25, 1.0), vec2(0.58, -0.2), vec2(0.06, -0.2));
        float d = 9.0; bool inside = false;
        for (int i = 0; i < 6; i++) {
            vec2 a = v[i], b = v[(i + 1) % 6];
            d = min(d, shape_seg(p, a, b));
            if ((a.y > p.y) != (b.y > p.y) && p.x < a.x + (b.x - a.x) * (p.y - a.y) / (b.y - a.y)) inside = !inside;
        }
        return inside ? -d : d;
    }
    if (k == 6) { float a = atan(p.x, -p.y); return (length(p) - 0.62 - 0.38 * pow(abs(cos(a * 3.0)), 0.6)) * 0.7; }
    if (k == 7) { vec2 q = vec2(abs(p.x) - 0.55, p.y); return abs(length(q * vec2(1.0, 1.15)) - 0.45) - 0.14; }
    if (k == 8) { float d = length(p - vec2(-0.5, 0.2)) - 0.45; d = min(d, length(p - vec2(0.0, -0.12)) - 0.6); d = min(d, length(p - vec2(0.55, 0.18)) - 0.45);
        return min(d, max(abs(p.x) - 0.52, abs(p.y - 0.4) - 0.25)); }
    if (k == 9) { float d = length((p - vec2(0.0, 0.2)) * vec2(0.92, 1.08)) - 0.72; vec2 q = vec2(abs(p.x), p.y);
        vec2 a = vec2(0.72, -0.95), b = vec2(0.12, -0.42), c = vec2(0.72, 0.05);
        float ear = max(max(dot(q - a, normalize(vec2(a.y - b.y, b.x - a.x))), dot(q - c, normalize(vec2(c.y - a.y, a.x - c.x)))), dot(q - b, normalize(vec2(b.y - c.y, c.x - b.x))));
        return min(d, ear); }
    if (k == 10) return max(length(p - vec2(0.0, 0.75)) - 1.25, length(p + vec2(0.0, 0.75)) - 1.25);
    if (k == 11) { float d = length((p - vec2(-0.3, 0.62)) * vec2(0.85, 1.15)) - 0.36; d = min(d, shape_seg(p, vec2(0.08, 0.58), vec2(0.08, -0.85)) - 0.09);
        return min(d, shape_seg(p, vec2(0.08, -0.85), vec2(0.62, -0.35)) - 0.13); }
    if (k == 12) { float d = length((p - vec2(0.0, 0.38)) * vec2(0.85, 1.1)) - 0.5;
        for (int i = 0; i < 4; i++) { float x = float(i) - 1.5; d = min(d, length(p - vec2(x * 0.46, -0.42 + 0.14 * x * x * 0.8)) - 0.22); }
        return d; }
    if (k == 13) { float d = shape_seg(p, vec2(0.0, 0.2), vec2(0.2, 1.0)) - 0.07;
        for (int i = 0; i < 4; i++) { float a = float(i) * PI * 0.5 + PI * 0.25; d = min(d, length(p - vec2(cos(a), sin(a)) * 0.48) - 0.4); }
        return d; }
    if (k == 14) { float c = length(p - vec2(0.0, 0.3)) - 0.62; float tip = max(abs(p.x) * 0.86 + abs(p.y + 0.0) * 0.5 - 0.54, p.y - 0.0); return min(c, max(tip, -p.y - 1.0)); }
    if (k == 15) return shape_poly(p, 8.0, 0.9);
    return abs(length(p) - 0.74) - 0.22;
}
// How far out p lies for outlines that grow evenly (rings, tunnels). 0 diamond, 1 triangle, 2 pentagon,
// 3 octagon, 4 flower, 5 plus, 6 wobbly
float gauge(int k, vec2 p) {
    float r = length(p), a = atan(p.x, -p.y);
    if (k == 0) return (abs(p.x) + abs(p.y)) * 0.8;
    if (k == 1) return shape_poly(p, 3.0, 0.0) * 1.5;
    if (k == 2) return shape_poly(p, 5.0, 0.0) * 1.15;
    if (k == 3) return shape_poly(p, 8.0, 0.0) * 1.05;
    if (k == 4) return r / (0.72 + 0.3 * pow(abs(cos(a * 3.0)), 0.6));
    if (k == 5) return min(max(abs(p.x) * 2.2, abs(p.y)), max(abs(p.x), abs(p.y) * 2.2));
    return r / (1.0 + 0.09 * sin(a * 7.0) + 0.05 * sin(a * 13.0));
}
float c_seg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; return length(pa - ba * sat(dot(pa, ba) / max(dot(ba, ba), 1e-8))); }
float c_ell(vec2 p, vec2 r) { float k0 = length(p / r), k1 = length(p / (r * r)); return k0 * (k0 - 1.0) / max(k1, 1e-5); }
float c_tri(vec2 p, vec2 a, vec2 b, vec2 c) {
    vec2 e0 = b - a, e1 = c - b, e2 = a - c, v0 = p - a, v1 = p - b, v2 = p - c;
    vec2 q0 = v0 - e0 * sat(dot(v0, e0) / dot(e0, e0)), q1 = v1 - e1 * sat(dot(v1, e1) / dot(e1, e1)), q2 = v2 - e2 * sat(dot(v2, e2) / dot(e2, e2));
    float s = sign(e0.x * e2.y - e0.y * e2.x);
    vec2 d = min(min(vec2(dot(q0, q0), s * (v0.x * e0.y - v0.y * e0.x)), vec2(dot(q1, q1), s * (v1.x * e1.y - v1.y * e1.x))), vec2(dot(q2, q2), s * (v2.x * e2.y - v2.y * e2.x)));
    return -sqrt(d.x) * sign(d.y);
}
float glow_at(float d, float w) { return exp(-d * d / (w * w)); }
// More flowers (kinds 50..57) and small flying things (60..65) for the particle effects.
vec3 sprite_more(int kind, vec2 p, float px, float seed, float time) {
    float r = length(p), a = atan(p.y, p.x), d = 1.0, second = 0.0, shade = 1.0, aa = max(px, 0.001);
    if (kind == 50) {                                                   // lotus: pointed cups in a fan
        d = 1.0;
        for (int i = -3; i <= 3; i++) { float fi = float(i); vec2 q = rot(-fi * 0.42) * (p - vec2(0.0, 0.45)) + vec2(0.0, 0.62);
            float e = max(length(q - vec2(0.45, 0.0)), length(q + vec2(0.45, 0.0))) - 0.68; if (e < d) { d = e; shade = 0.7 + 0.45 * sat(0.5 - q.y) - 0.04 * abs(fi); } } }
    else if (kind == 51) {                                              // poppy: four wide petals, dark eye
        d = r - 0.62 - 0.33 * pow(abs(cos((a + seed) * 2.0)), 0.5); shade = 0.72 + 0.34 * sat(r) - 0.12 * pow(abs(sin((a + seed) * 2.0)), 8.0);
        if (r < 0.3) { second = 1.0; shade = 0.25 + 0.5 * step(0.55, noise(p * 22.0)); } }
    else if (kind == 52) {                                              // lily: six slim petals with freckles
        float k = TAU / 6.0, aa_ = mod(a + seed, k) - k * 0.5; vec2 q = vec2(cos(aa_), sin(aa_)) * r;
        d = max(length(q - vec2(0.45, 0.42)), length(q - vec2(0.45, -0.42))) - 0.66; shade = 0.75 + 0.35 * r - 0.3 * glow_at(q.y, 0.03) - 0.25 * step(0.82, noise(p * 14.0)) * step(r, 0.55);
        if (r < 0.14) { second = 1.0; d = r - 0.14; } }
    else if (kind == 53) {                                              // lavender sprig
        d = max(abs(p.x - 0.06 * p.y) - 0.04, abs(p.y - 0.2) - 0.8); second = 1.0;
        for (int i = 0; i < 11; i++) { float fi = float(i); vec2 at = vec2((mod(fi, 2.0) - 0.5) * 0.3 * (0.4 + fi / 11.0), -0.9 + fi * 0.115);
            float e = length((p - at) * vec2(1.3, 0.9)) - 0.15; if (e < d) { d = e; second = 0.0; shade = 0.75 + 0.3 * sat(at.y - p.y + 0.4) + 0.15 * sin(fi * 3.0); } } }
    else if (kind == 54) {                                              // hydrangea: a ball of tiny blooms
        d = 1.0;
        for (int i = 0; i < 13; i++) { float fi = float(i), rr = 0.66 * sqrt(fi / 13.0); vec2 at = vec2(cos(fi * 2.4 + seed), sin(fi * 2.4 + seed)) * rr; vec2 q = p - at;
            float e = length(q) - 0.2 - 0.12 * abs(cos(atan(q.y, q.x) * 2.0 + fi)); if (e < 0.0) { d = e; shade = 0.72 + 0.3 * hash11(fi + seed) + 0.25 * sat(length(q) * 3.0 - 0.3); second = step(length(q), 0.055); } } }
    else if (kind == 55) {                                              // dandelion clock
        float k = TAU / 26.0, id = floor(a / k), aa_ = mod(a, k) - k * 0.5; float len = 0.82 + 0.16 * hash11(id + seed);
        float spoke = max(abs(aa_) * r - 0.012, r - len); float tuft = length(p - vec2(cos((id + 0.5) * k), sin((id + 0.5) * k)) * len) - 0.085;
        d = min(min(spoke, tuft), r - 0.13); second = step(r, 0.14); }
    else if (kind == 56) {                                              // forget-me-not
        d = 1.0; for (int i = 0; i < 5; i++) { float an = float(i) * TAU / 5.0 + seed; d = min(d, length(p - vec2(cos(an), sin(an)) * 0.55) - 0.4); }
        shade = 0.85 + 0.2 * r; if (r < 0.24) { second = 1.0; shade = r < 0.11 ? 0.35 : 1.0; } }
    else if (kind == 57) {                                              // hibiscus
        d = r - 0.72 - 0.2 * pow(abs(sin((a + seed) * 2.5)), 0.4) - 0.04 * sin(a * 23.0); shade = 0.55 + 0.55 * smoothstep(0.1, 0.65, r) - 0.1 * pow(abs(cos(a * 19.0)), 6.0);
        float stalk = c_seg(p, vec2(0.0), vec2(0.45, -0.5)) - 0.06; float tip = length(p - vec2(0.45, -0.5)) - 0.14; if (min(stalk, tip) < 0.0) { d = min(d, min(stalk, tip)); second = 1.0; } }
    else {
        float flap = sin(time * (9.0 + 4.0 * seed) + seed * 9.0); vec2 m = vec2(abs(p.x), p.y);
        if (kind == 60) { vec2 w = rot(flap * 0.45) * (m - vec2(0.1, 0.0)); float wing = max(c_ell(w - vec2(0.55, -0.08), vec2(0.6, 0.4)), -min(length(w - vec2(0.35, 0.34)) - 0.2, length(w - vec2(0.76, 0.3)) - 0.2));
            d = min(min(wing, c_ell(p, vec2(0.17, 0.33))), c_tri(m, vec2(0.02, -0.25), vec2(0.17, -0.55), vec2(0.18, -0.15))); shade = 1.0; second = step(length(vec2(m.x - 0.07, p.y + 0.14)), 0.045); }
        else if (kind == 61) { vec2 w = rot(flap * 0.6) * m; d = min(c_ell(rot(0.3) * (w - vec2(0.48, -0.05)), vec2(0.52, 0.12)), c_ell(p, vec2(0.16, 0.34))); d = min(d, length(p - vec2(0.0, -0.32)) - 0.14); shade = 0.85 + 0.2 * p.y; }
        else if (kind == 62) { vec2 w = rot(flap * 0.2) * m; d = min(c_ell(rot(0.18) * (w - vec2(0.5, -0.24)), vec2(0.52, 0.13)), c_ell(rot(-0.2) * (w - vec2(0.45, 0.1)), vec2(0.44, 0.11))); shade = 1.0; second = 1.0;
            float body = min(c_seg(p, vec2(0.0, -0.3), vec2(0.0, 0.8)) - 0.07, length(p - vec2(0.0, -0.36)) - 0.14); if (body < d) { d = body; second = 0.0; shade = 0.7; } }
        else if (kind == 63) { float wing = c_ell(rot(0.5 + flap * 0.4) * (m - vec2(0.36, -0.34)), vec2(0.4, 0.24)); float body = c_ell(p - vec2(0.0, 0.12), vec2(0.4, 0.52)); d = min(wing, body); second = step(wing, body);
            shade = second > 0.5 ? 1.0 : step(0.5, fract(p.y * 3.2 + 0.1)) * 0.75 + 0.22; }
        else if (kind == 64) { float wing = min(c_ell(rot(-0.5 + flap * 0.35) * (m - vec2(0.45, -0.26)), vec2(0.52, 0.24)), c_ell(rot(0.55 + flap * 0.35) * (m - vec2(0.36, 0.26)), vec2(0.34, 0.17)));
            float body = min(c_seg(p, vec2(0.0, -0.1), vec2(0.0, 0.5)) - 0.09, length(p - vec2(0.0, -0.3)) - 0.17); d = min(wing, body); second = step(body, wing); shade = 1.0 + 0.3 * exp(-r * 3.0); }
        else { float wing = min(c_ell(rot(-0.3 + flap * 0.3) * (m - vec2(0.45, -0.14)), vec2(0.55, 0.38)), c_ell(m - vec2(0.3, 0.35), vec2(0.32, 0.26))); float body = c_ell(p - vec2(0.0, 0.05), vec2(0.12, 0.55));
            d = min(wing, body); shade = body < wing ? 0.5 : 0.8 + 0.35 * noise(p * 9.0 + seed * 9.0); second = step(length(vec2(m.x - 0.5, p.y + 0.14)), 0.14); } }
    return vec3(sat(0.5 - d / aa), second, shade);
}
// A shape of radius 1 around p=0. Returns (coverage, second colour amount, shade).
// 0 dot, 1 glow, 2 star, 3 heart, 4 snowflake, 5 sakura, 6 daisy, 7 rose, 8 tulip, 9 sunflower,
// 10 leaf, 11 confetti, 12 petal, 13 sparkle, 14 hexagon, 15 ring, 16 butterfly, 17 maple leaf, 18 feather
vec3 sprite(int kind, vec2 p, float px, float seed, float time) {
    float r = length(p), d = 1.0, second = 0.0, shade = 1.0, a = atan(p.y, p.x);
    if (kind == 0) d = r - 0.85;
    else if (kind == 1) return vec3(exp(-r * r * 4.0), 0.0, 1.0);
    else if (kind == 2) { float s = cos(mod(a + PI / 2.0, TAU / 5.0) - PI / 5.0); d = r * s - 0.42 - 0.45 * pow(abs(cos(a * 2.5 + PI * 1.25)), 6.0); }
    else if (kind == 3) d = sd_heart(p);
    else if (kind == 4) { float k = TAU / 6.0, aa = abs(mod(a + k * 0.5, k) - k * 0.5); vec2 q = vec2(cos(aa), sin(aa)) * r;
        d = max(abs(q.y) - 0.07, r - 0.95);
        d = min(d, max(abs((q.y - (q.x - 0.45) * 0.9)) - 0.06, max(0.45 - q.x, q.x - 0.72)));
        d = min(d, r - 0.16); }
    else if (kind == 5) { float k = TAU / 5.0, aa = mod(a + k * 0.5, k) - k * 0.5;
        d = r - (0.95 - 0.16 * exp(-abs(aa) * 14.0)) * (0.55 + 0.45 * cos(aa * 2.3));
        second = 1.0 - smoothstep(0.14, 0.34, r); shade = 0.82 + 0.18 * r; }
    else if (kind == 6) { d = petals(p, 13.0, 1.0, 0.14); if (r < 0.3) { d = r - 0.3; second = 1.0; } }
    else if (kind == 7) return rose(p, px, seed);
    else if (kind == 8) { vec2 q = p - vec2(0.0, -0.05); d = length(q / vec2(0.62, 0.82)) - 1.0; d = max(d, -(q.y + 0.35 - abs(fract(q.x * 1.6 + 0.5) - 0.5) * 0.9));
        shade = 0.75 + 0.25 * smoothstep(0.0, 0.5, abs(q.x)); float stem = max(abs(p.x) - 0.06, max(0.6 - p.y, p.y - 1.0)); if (stem < d) { d = stem; second = 1.0; } }
    else if (kind == 9) { d = min(petals(p, 16.0, 1.0, 0.12), petals(rot(0.2) * p, 16.0, 0.85, 0.12)); if (r < 0.42) { d = r - 0.42; second = 1.0; shade = 0.6 + 0.4 * noise(p * 14.0); } }
    else if (kind == 10) { vec2 q = rot(0.6) * p; d = length(q - vec2(0.0, clamp(q.y, -0.0, 0.0))) ; d = max(length(q - vec2(0.55, 0.0)) - 1.0, length(q + vec2(0.55, 0.0)) - 1.0);
        shade = 0.7 + 0.3 * smoothstep(0.0, 0.07, abs(q.x)); }
    else if (kind == 11) { float flip = abs(cos(time * (2.0 + 3.0 * seed) + seed * 40.0)); vec2 q = abs(p) - vec2(0.75 * max(flip, 0.12), 0.5); d = max(q.x, q.y); shade = 0.55 + 0.45 * flip; }
    else if (kind == 12) { vec2 q = p; d = length(q / vec2(0.55 - 0.18 * q.y, 0.9)) - 1.0; d = max(d, -(length(q - vec2(0.0, -1.0)) - 0.22)); shade = 0.8 + 0.2 * q.y; }
    else if (kind == 13) { float c = max(exp(-abs(p.x) * 14.0) * exp(-abs(p.y) * 2.4), exp(-abs(p.y) * 14.0) * exp(-abs(p.x) * 2.4)); return vec3(sat(c + exp(-r * r * 14.0)), 0.0, 1.0); }
    else if (kind == 14) { vec2 q = abs(p); d = max(q.x * 0.866 + q.y * 0.5, q.y) - 0.82; }
    else if (kind == 15) d = abs(r - 0.78) - 0.09;
    else if (kind == 16) { float flap = 0.35 + 0.65 * abs(sin(time * (5.0 + 4.0 * seed) + seed * 9.0)); vec2 q = vec2(abs(p.x) / flap, p.y);
        d = min(length((q - vec2(0.5, -0.28)) / vec2(0.52, 0.42)) - 1.0, length((q - vec2(0.38, 0.38)) / vec2(0.36, 0.34)) - 1.0);
        second = 1.0 - smoothstep(0.1, 0.25, length(q - vec2(0.55, -0.3))); float body = length(p / vec2(0.07, 0.6)) - 1.0; if (body < d) { d = body; shade = 0.25; } }
    else if (kind == 17) { d = sd_maple(p); shade = 0.78 + 0.22 * smoothstep(0.0, 0.05, min(abs(p.x), abs(p.y - 0.1 + abs(p.x) * 0.55))); }
    else if (kind >= 50) return sprite_more(kind, p, px, seed, time);
    else if (kind >= 30) d = shape_sd(kind - 30, p);
    else { vec2 q = rot(0.5) * p; d = length(q / vec2(0.3 + 0.05 * sin(q.y * 30.0), 0.95)) - 1.0; shade = 0.65 + 0.35 * smoothstep(0.0, 0.05, abs(q.x)); }
    return vec3(sat(0.5 - d / max(px, 0.001)), second, shade);
}
// A field of drifting sprites in three depths. size is in picture pixels at full size,
// move is the distance travelled so far (in picture heights). Returns premultiplied RGBA.
vec4 swarm(vec2 uv, float count, float size, vec2 move, float sway, int kind, vec3 c1, vec3 c2,
           float rainbow, float spin, float seed, float time) {
    vec4 acc = vec4(0.0);
    if (count < 0.5) return acc;
    float cell = sqrt(3.0 * aspect() / count), s = size * u_scale / u_res.y;
    vec2 p = uv * vec2(aspect(), 1.0);
    for (int l = 0; l < 3; l++) {
        float near = 0.5 + 0.25 * float(l);
        vec2 q = (p - move * near) / cell + vec2(float(l) * 31.7 + seed, float(l) * 17.3);
        vec2 n = floor(q);
        int R = int(clamp(ceil(s * near * 1.6 / cell), 1.0, 3.0));
        for (int j = -R; j <= R; j++) for (int i = -R; i <= R; i++) {
            vec2 id = n + vec2(i, j), h = hash22(id);
            float h2 = hash21(id + 5.3);
            vec2 pos = id + h;
            pos.x += sin(time * (0.8 + h2) + h.y * TAU) * min(sway / cell, 0.6);
            vec2 d = (q - pos) * cell;
            float radius = max(s * near * (0.65 + 0.7 * h2), 0.7 / u_res.y);
            if (dot(d, d) > radius * radius * 3.0) continue;
            float ang = spin == 0.0 ? 0.0 : h.x * TAU + spin * time * (h2 - 0.5) * 4.0;
            vec3 sp = sprite(kind, rot(ang) * d / radius, 1.4 / (radius * u_res.y), h2, time);
            vec3 base = mix(c1, hsv2rgb(vec3(h2 * 7.31, 0.7, 1.0)), rainbow);
            vec3 col = mix(base, c2, sp.y) * sp.z;
            float a = sp.x * (0.55 + 0.45 * near);
            acc = acc * (1.0 - a) + vec4(col * a, a);
        }
    }
    return acc;
}
"""

CHIBI = r"""
// Drawing kit for the cute characters. Shapes are painted one over another into a premultiplied colour,
// each with an outline. q is in character units (about 1 = half its height), y points down.
void paint(inout vec4 acc, float d, vec3 color, float px) { float a = sat(0.5 - d / px); acc = acc * (1.0 - a) + vec4(color * a, a); }
void part(inout vec4 acc, float d, vec3 color, float px, float lw) {      // fill with a dark outline
    paint(acc, d - lw, color * 0.22 + vec3(0.05, 0.02, 0.06), px);
    paint(acc, d, color, px);
}
// Eyes, brows, mouth and blush. q: face units, eyes at x = +-0.42, y = 0; mouth near y = 0.34.
// 0 happy, 1 laughing, 2 sad, 3 crying, 4 angry, 5 surprised, 6 shy, 7 sleepy, 8 in love, 9 dizzy,
// 10 smug, 11 scared, 12 wink, 13 cat smile, 14 deadpan, 15 starry, 16 tongue out, 17 determined,
// 18 nervous, 19 knocked out, 20 fox eyes, 21 no face
int face_parts = 0;                 // 0 eyes and mouth, 1 eyes only, 2 mouth only
void chibi_face(inout vec4 acc, vec2 q, int e, float t, float px) {
    if (e == 21) return;
    vec3 ink = vec3(0.13, 0.07, 0.11), pink = vec3(1.0, 0.45, 0.55);
    if (face_parts != 2) {
    float side = q.x < 0.0 ? -1.0 : 1.0;
    vec2 m = vec2(abs(q.x) - 0.42, q.y);                        // one eye, mirrored
    float blink = smoothstep(0.93, 0.97, fract(t * 0.27)) * smoothstep(1.0, 0.985, fract(t * 0.27));
    bool closed_up = e == 1 || e == 6 || e == 13 || (e == 12 && side > 0.0) || (e == 16 && side < 0.0);
    float blush = e == 6 || e == 8 ? 0.85 : e == 14 || e == 19 || e == 11 ? 0.0 : 0.5;
    float b = c_ell(vec2(abs(q.x) - 0.62, q.y - 0.24), vec2(0.17, 0.1));
    float ba = sat(-b / 0.08 + 0.3) * blush; acc = acc * (1.0 - ba) + vec4(pink * ba, ba);
    if (e == 20) {                                     // fox eyes: long and narrow, swept up at the outer corner
        vec2 z = rot(0.36) * m;
        paint(acc, c_ell(rot(0.36) * (m - vec2(0.09, -0.07)), vec2(0.17, 0.07)), vec3(0.93, 0.25, 0.22), px);
        float lens = max(length(z - vec2(0.0, 0.23)) - 0.31, length(z + vec2(0.0, 0.22)) - 0.31);
        paint(acc, lens - 0.02, ink, px);
        paint(acc, max(lens + 0.012, length(z) - 0.085), vec3(1.0, 0.78, 0.2), px);
        paint(acc, max(lens + 0.012, c_ell(z, vec2(0.02, 0.08))), ink, px);
        paint(acc, c_seg(z, vec2(0.16, -0.01), vec2(0.31, -0.06)) - 0.022, ink, px);
    }
    else if (closed_up) paint(acc, max(abs(length(m - vec2(0.0, 0.07)) - 0.13) - 0.035, m.y - 0.05), ink, px);
    else if (e == 7) paint(acc, max(abs(length(m + vec2(0.0, 0.07)) - 0.13) - 0.032, 0.02 - m.y), ink, px);
    else if (e == 19) { vec2 z = abs(rot(PI * 0.25) * m); paint(acc, max(min(z.x, z.y) - 0.035, max(z.x, z.y) - 0.17), ink, px); }
    else if (e == 9) { float r = length(m), a = atan(m.y, m.x); paint(acc, max(abs(fract(r * 11.0 - a * side / TAU - t * 2.0) - 0.5) / 11.0 - 0.018, r - 0.19), ink, px); }
    else if (e == 8) { paint(acc, sd_heart(m / 0.19 / (1.0 + 0.1 * sin(t * 7.0))) * 0.19, vec3(0.95, 0.2, 0.42), px); paint(acc, length(m - vec2(-0.05, -0.06)) - 0.035, vec3(1.0), px); }
    else if (e == 14) paint(acc, max(abs(m.x) - 0.15, abs(m.y) - 0.032), ink, px);
    else {
        vec2 size = e == 5 || e == 11 ? vec2(0.19, 0.22) : vec2(0.15, 0.2);
        float d = c_ell(m, size * vec2(1.0, max(0.12, 1.0 - blink)));
        if (e == 10) d = max(d, -(m.y + 0.02 - m.x * side * 0.25));
        if (e == 4 || e == 17) d = max(d, -(m.y + 0.07 + m.x * 0.55));
        paint(acc, d, ink, px);
        if (e == 11 || e == 5) paint(acc, max(d + 0.045, -1.0), vec3(1.0), px), paint(acc, length(m) - 0.055, ink, px);
        else if (e == 15) { float a = atan(m.x, -m.y) + t; paint(acc, max(d, length(m) - 0.13 * (0.45 + 0.55 * pow(abs(cos(a * 2.0)), 5.0))), vec3(1.0, 0.92, 0.4), px); }
        else if (blink < 0.5) { paint(acc, max(d, length(m - vec2(-0.05, -0.08)) - 0.065), vec3(1.0), px); paint(acc, max(d, length(m - vec2(0.05, 0.08)) - 0.032), vec3(1.0), px); }
    }
    if (e == 2 || e == 3 || e == 11 || e == 18) paint(acc, c_seg(m, vec2(-0.13, -0.3), vec2(0.13, -0.38)) - 0.028, ink, px);
    if (e == 4 || e == 17) paint(acc, c_seg(m, vec2(-0.16, -0.36), vec2(0.14, -0.22)) - 0.034, ink, px);
    if (e == 10) paint(acc, c_seg(m, vec2(-0.14, -0.3), vec2(0.14, side > 0.0 ? -0.4 : -0.3)) - 0.028, ink, px);
    if (e == 3) { float flow = 0.6 + 0.4 * sin(q.y * 26.0 - t * 14.0);
        paint(acc, max(abs(m.x - 0.03 * sin(q.y * 9.0 + t * 5.0)) - 0.075, max(0.16 - m.y, m.y - 0.85)), mix(vec3(0.5, 0.8, 1.0), vec3(0.85, 0.95, 1.0), flow), px); }
    if (e == 18) { vec2 s = q - vec2(0.86, -0.42 + 0.12 * fract(t * 0.6)); paint(acc, min(length(s - vec2(0.0, 0.08)) - 0.1, max(abs(s.x) * 0.9 + abs(s.y + 0.03) * 0.5 - 0.09, s.y - 0.06)), vec3(0.6, 0.85, 1.0), px); }
    }
    if (face_parts == 1) return;
    vec2 o = q - vec2(0.0, 0.34);
    float smile = max(abs(length(o - vec2(0.0, -0.1)) - 0.16) - 0.028, 0.02 - o.y);
    float open_ = max(length(o - vec2(0.0, -0.04)) - 0.2, -0.04 - o.y);
    if (e == 0 || e == 12 || e == 8 && false) paint(acc, smile, ink, px);
    else if (e == 1 || e == 15 || e == 8) { paint(acc, open_, vec3(0.5, 0.1, 0.16), px); paint(acc, max(open_, length(o - vec2(0.0, 0.2)) - 0.14), pink, px); }
    else if (e == 2 || e == 3) paint(acc, max(abs(length(o - vec2(0.0, 0.16)) - 0.14) - 0.028, o.y - 0.06), ink, px);
    else if (e == 4) paint(acc, c_ell(o - vec2(0.0, 0.05), vec2(0.17, 0.09 + 0.02 * sin(t * 18.0))), vec3(0.45, 0.08, 0.1), px);
    else if (e == 5) paint(acc, c_ell(o - vec2(0.0, 0.04), vec2(0.09, 0.13)), vec3(0.45, 0.08, 0.12), px);
    else if (e == 13 || e == 20) paint(acc, max(abs(length(vec2(abs(o.x) - 0.09, o.y)) - 0.09) - 0.025, -o.y), ink, px);
    else if (e == 16) { paint(acc, c_ell(o - vec2(0.05, 0.08), vec2(0.09, 0.12)), pink, px); paint(acc, c_seg(o, vec2(-0.17, 0.0), vec2(0.17, 0.0)) - 0.028, ink, px); }
    else if (e == 10) paint(acc, max(abs(length(o - vec2(0.08, -0.12)) - 0.19) - 0.028, max(0.02 - o.y, -o.x + 0.0)), ink, px);
    else if (e == 11 || e == 18) paint(acc, max(abs(o.y - 0.035 * sin(o.x * 36.0 + t * 8.0)) - 0.026, abs(o.x) - 0.18), ink, px);
    else if (e == 14 || e == 17 || e == 7) paint(acc, max(abs(o.x) - (e == 7 ? 0.06 : 0.14), abs(o.y) - 0.026), ink, px);
    else if (e == 6) paint(acc, max(abs(o.y - 0.02 * sin(o.x * 40.0)) - 0.024, abs(o.x) - 0.12), ink, px);
    else paint(acc, c_ell(o - vec2(0.0, 0.03), vec2(0.1, 0.07)), vec3(0.45, 0.08, 0.12), px);
}
// A bent, tapering limb from a through b to c, thick r0 at the start and r1 at the end.
float tube(vec2 p, vec2 a, vec2 b, vec2 c, float r0, float r1) {
    float d = 1e3; vec2 before = a;
    for (int i = 1; i <= 10; i++) {
        float s = float(i) / 10.0; vec2 now = mix(mix(a, b, s), mix(b, c, s), s), e = now - before, w = p - before;
        float h = sat(dot(w, e) / max(dot(e, e), 1e-6));
        d = min(d, length(w - e * h) - mix(r0, r1, (float(i - 1) + h) / 10.0));
        before = now;
    }
    return d;
}
float c_glow(float d, float w) { return exp(-d * d / (w * w)); }
// Where buddy number i of n is, and how it is squashed: xy centre, zw scale.
// motion: 0 gentle bobbing, 1 hopping, 2 walking across, 3 peeking from below, 4 still, 5 floating about
vec4 buddy(int i, int n, int motion, vec2 centre, float size, float t) {
    float fi = float(i), ph = hash11(fi * 3.7 + 0.5) * TAU;
    vec2 at = centre, squash = vec2(1.0);
    if (n > 1) { float row = float(i % 2); at.x += (fi - float(n - 1) * 0.5) * size * 1.7; at.y += (row - 0.5) * size * 0.5; }
    if (motion == 0) { float b = sin(t * 2.6 + ph); squash = vec2(1.0 - 0.03 * b, 1.0 + 0.03 * b); at.y -= b * size * 0.03; }
    else if (motion == 1) { float k = fract(t * 1.1 + ph / TAU), air = max(0.0, sin(k * PI / 0.75)) * step(k, 0.75), land = c_glow(k - 0.85, 0.08);
        at.y -= air * size * 1.1; squash = vec2(1.0 + land * 0.22 - air * 0.07, 1.0 - land * 0.22 + air * 0.1); }
    else if (motion == 2) { float span = aspect() + size * 4.0; at.x = mod(at.x + t * 0.16 + size * 2.0, span) - size * 2.0; at.y -= abs(sin(t * 7.0 + ph)) * size * 0.14; }
    else if (motion == 3) { float k = smoothstep(0.0, 1.0, sat((sin(t * 1.2 + ph) + 0.55) * 1.6)); at.y += (1.0 - k) * size * 2.0; }
    else if (motion == 5) at += vec2(sin(t * 0.7 + ph), sin(t * 1.1 + ph * 2.0)) * size * 0.45;
    return vec4(at, squash);
}
"""

WATER = r"""
// Rain on a window, worked out from the time alone: small drops appear and wait, bigger ones run
// down, swallow those in their way and leave a wet trail with little beads behind. Every drop is a
// soft field and the fields add up, so any two that touch flow together into one shape.
struct Water { float cover; vec2 lean; float wet; float side; };
struct Blob { float f; vec2 grad; vec2 mid; float r; };
void blob(inout Blob b, vec2 p, vec2 c, float R) {
    float S = R * 1.6; vec2 d = p - c; float q = dot(d, d) / (S * S);
    if (q >= 1.0 || R <= 0.0) return;
    float k = 1.0 - q;
    b.f += k * k * k; b.grad -= 6.0 * k * k * d / (S * S); b.mid += c * k * k * k; b.r += R * k * k * k;
}
// one running drop per column: its speed, radius, how far down it is and which run this is
struct Run { bool on; float rate, R, k, cycle, head; };
Run runner(float col, float cell, float t, float running) {
    float h = hash11(col * 1.371 + 5.17), h2 = hash11(col * 2.113 + 1.3);
    Run r; r.on = h < running; r.rate = 0.2 + 0.28 * h2;
    float tt = t * r.rate + hash11(col + 0.71) * 13.0; r.cycle = floor(tt); r.k = fract(tt);
    r.R = cell * (0.3 + 0.16 * hash11(col + 2.9)) * (0.85 + 0.3 * r.k);
    r.head = -0.15 + 1.35 * (r.k + sin(r.k * TAU * 4.0) / (TAU * 4.0) * 0.85);     // stick and slip
    return r;
}
float run_x(float col, float y, float cycle, float cell) {
    return (col + 0.5) * cell * 1.8 + (noise(vec2(y / cell * 0.6 + cycle * 7.3, col * 3.1)) - 0.5) * cell * 1.2;
}
// time since the drop of this column was last at height y, and on which of its runs
vec2 run_age(Run r, float y) {
    float at = (y + 0.15) / 1.35;
    return y < r.head ? vec2(max(0.0, r.k - at) / r.rate, r.cycle) : vec2(max(0.0, r.k + 1.0 - at) / r.rate, r.cycle - 1.0);
}
Water water(vec2 p, float cell, float amount, float t, float running, float fade) {
    Blob b = Blob(0.0, vec2(0.0), vec2(0.0), 0.0);
    Water w = Water(0.0, vec2(0.0), 0.0, 0.0);
    float cw = cell * 1.8, column = floor(p.x / cw);
    for (int i = -1; i <= 1; i++) {                                    // running drops and trails
        float col = column + float(i); Run r = runner(col, cell, t, running);
        if (!r.on) continue;
        float hx = run_x(col, r.head, r.cycle, cell);
        blob(b, p, vec2(hx, r.head), r.R);
        blob(b, p, vec2(run_x(col, r.head - r.R * 0.85, r.cycle, cell), r.head - r.R * 0.85), r.R * 0.62);
        vec2 a = run_age(r, p.y);
        float x = run_x(col, p.y, a.y, cell), width = r.R * 0.55 * (0.6 + 0.4 * exp(-a.x * 0.4));
        float trail = smoothstep(width, width * 0.45, abs(p.x - x)) * exp(-a.x * fade);
        if (trail > w.wet) { w.wet = trail; w.side = clamp((p.x - x) / width, -1.0, 1.0); }
        float gap = r.R * 1.2, row = floor(p.y / gap);
        for (int j = -1; j <= 1; j++) {                                  // beads left on the way
            vec2 h = hash22(vec2(row + float(j), col * 17.0 + a.y));
            float y = (row + float(j) + 0.15 + 0.7 * h.x) * gap;
            if (h.y < 0.35 || (y < r.head && r.head - y < r.R * 1.7)) continue;
            vec2 ab = run_age(r, y);
            float br = r.R * (0.14 + 0.24 * h.y * h.y) * exp(-ab.x * fade * 0.5);
            blob(b, p, vec2(run_x(col, y, ab.y, cell) + (h.x - 0.5) * r.R * 0.5, y), br);
        }
    }
    for (int layer = 0; layer < 2; layer++) {                            // drops that sit still
        float cs = cell * (layer == 0 ? 1.0 : 0.42);
        vec2 q = p / cs + float(layer) * 19.3, n = floor(q);
        for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
            vec2 id = n + vec2(i, j), h = hash22(id); float h2 = hash21(id + 2.0);
            vec2 c = (id + 0.1 + 0.8 * h - float(layer) * 19.3) * cs;
            float wanted = amount * (layer == 0 ? 0.6 : 0.85) * energy(c / vec2(aspect(), 1.0), 1.0);
            if (h2 >= wanted) continue;
            float R = cs * (0.15 + 0.22 * hash21(id + 7.0) * hash21(id + 9.0) + 0.06);
            if (dot(p - c, p - c) > 2.6 * R * R) continue;
            float under = floor(c.x / cw);                               // has a running drop taken it?
            for (int k = -1; k <= 1; k++) {
                float col = under + float(k); Run r = runner(col, cell, t, running);
                if (!r.on) continue;
                vec2 a = run_age(r, c.y);
                if (abs(c.x - run_x(col, c.y, a.y, cell)) < r.R * 0.8 + R) R *= smoothstep(1.2, 7.0, a.x);
            }
            blob(b, p, c, R);
        }
    }
    if (b.f > 0.0) {
        float d = (b.f - 0.226) / max(length(b.grad), 8.0);              // about the distance to the rim
        w.cover = sat(d * u_res.y * 0.8 + 0.5);
        vec2 lean = (p - b.mid / b.f) / max(b.r / b.f, 1e-4);
        w.lean = lean / max(1.0, length(lean));
    }
    return w;
}
"""

# Many graphics cards return rubbish for pow() of a negative number, even with an even exponent
# (half of a picture turns black). Shaders here mean the size of the number, so say so.
SAFE_POW = "#define pow(a, b) pow(abs(a), b)\n"

HEADER = """#version 330
""" + SAFE_POW + """uniform sampler2D u_image, u_original, u_field, u_warp;
uniform vec2 u_res;
uniform float u_time, u_scale;
uniform int u_pass, u_has_field, u_beats;
uniform sampler2D u_audio;                          // see rubedo/analysis.py
uniform float u_level, u_bass, u_mid, u_treble, u_beat, u_since;
float audio_row(float x, float row) { return texture(u_audio, vec2(clamp(x, 0.0, 1.0) * 255.0 / 256.0 + 0.5 / 256.0, (row + 0.5) / 66.0)).r; }
float heard_spec(float x) { return audio_row(x, 0.0); }                   // loudness of low (0) to high (1) tones
float heard_wave(float x) { return audio_row(x, 1.0); }                   // the waveform, -1..1
float heard_past(float x, float age) { return audio_row(x, 2.0 + clamp(age, 0.0, 1.0) * 63.0); }   // age 0 now, 1 two seconds ago
in vec2 v_uv;
out vec4 f_color;
"""


TOGETHER = 8          # how many copies of one effect can act together


def effect_source(params, body, together=()):
    """The whole fragment shader of an effect: header, uniforms for its parameters, its code."""
    lines = [HEADER]
    for p in params:
        if p.id in ("strength", "shape_only", "react", "playback") or p.type in ("field", "warp"):
            continue
        kind = {"float": "float", "color": "vec3"}.get(p.type, "int")
        lines.append(f"uniform {kind} p_{p.id};\n")
        if p.integrate:
            lines.append(f"uniform float t_{p.id};\n")
    if together:          # arrays with one entry per copy of the effect: all_<id>[i], all_count
        lines.append(f"uniform int all_count;\nuniform float all_strength[{TOGETHER}];\n")
        for p in params:
            if p.id in together:
                kind = "vec3" if p.type == "color" else "float"
                lines.append(f"uniform {kind} all_{p.id}[{TOGETHER}];\n")
                if p.integrate:
                    lines.append(f"uniform float all_t_{p.id}[{TOGETHER}];\n")
    return "".join(lines) + LIBRARY + SAMPLING + SPRITES + CHIBI + WATER + "\n#line 1\n" + body + """
void main() { f_color = vec4(sat(effect(v_uv)), 1.0); }
"""


def transition_source(params, body):
    lines = ["#version 330\n" + SAFE_POW + "uniform sampler2D u_from, u_to;\nuniform vec2 u_res;\nuniform float u_progress;\n"
             "in vec2 v_uv;\nout vec4 f_color;\n"]
    for p in params:
        kind = {"float": "float", "color": "vec3"}.get(p.type, "int")
        lines.append(f"uniform {kind} p_{p.id};\n")
    return "".join(lines) + LIBRARY + """
// premultiplied RGBA of the old and the new picture
vec4 from(vec2 uv) { return texture(u_from, uv); }
vec4 to(vec2 uv) { return texture(u_to, uv); }
// the same, but nothing outside the picture; and one layer laid over another
float in_picture(vec2 p) { return step(0.0, p.x) * step(p.x, 1.0) * step(0.0, p.y) * step(p.y, 1.0); }
vec4 from_in(vec2 p) { return texture(u_from, p) * in_picture(p); }
vec4 to_in(vec2 p) { return texture(u_to, p) * in_picture(p); }
vec4 layer_over(vec4 top, vec4 under) { return top + under * (1.0 - top.a); }
""" + "\n#line 1\n" + body + """
void main() { f_color = clamp(transition(v_uv, u_progress), 0.0, 1.0); }
"""
