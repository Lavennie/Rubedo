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
    else if (kind == 7) { d = r - 0.9 - 0.06 * cos(a * 5.0); float s = sin(a * 1.0 + r * 13.0 + seed * 6.0); shade = 0.62 + 0.38 * smoothstep(-0.3, 0.6, s); second = 1.0 - smoothstep(0.1, 0.3, r); }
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

HEADER = """#version 330
uniform sampler2D u_image, u_original, u_field, u_warp;
uniform vec2 u_res;
uniform float u_time, u_scale;
uniform int u_pass, u_has_field;
in vec2 v_uv;
out vec4 f_color;
"""


def effect_source(params, body):
    """The whole fragment shader of an effect: header, uniforms for its parameters, its code."""
    lines = [HEADER]
    for p in params:
        if p.id == "strength" or p.type in ("field", "warp"):
            continue
        kind = {"float": "float", "color": "vec3"}.get(p.type, "int")
        lines.append(f"uniform {kind} p_{p.id};\n")
        if p.integrate:
            lines.append(f"uniform float t_{p.id};\n")
    return "".join(lines) + LIBRARY + SAMPLING + SPRITES + "\n#line 1\n" + body + """
void main() { f_color = vec4(sat(effect(v_uv)), 1.0); }
"""


def transition_source(params, body):
    lines = ["#version 330\nuniform sampler2D u_from, u_to;\nuniform vec2 u_res;\nuniform float u_progress;\n"
             "in vec2 v_uv;\nout vec4 f_color;\n"]
    for p in params:
        kind = {"float": "float", "color": "vec3"}.get(p.type, "int")
        lines.append(f"uniform {kind} p_{p.id};\n")
    return "".join(lines) + LIBRARY + """
// premultiplied RGBA of the old and the new picture
vec4 from(vec2 uv) { return texture(u_from, uv); }
vec4 to(vec2 uv) { return texture(u_to, uv); }
""" + "\n#line 1\n" + body + """
void main() { f_color = clamp(transition(v_uv, u_progress), 0.0, 1.0); }
"""
