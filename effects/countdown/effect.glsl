float seg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; return length(pa - ba * sat(dot(pa, ba) / max(dot(ba, ba), 1e-8))); }
float gl(float d, float w) { return exp(-d * d / (w * w)); }
float ink(float d) { return sat(0.5 - d * u_res.y); }                       // filled where d < 0
float stroke(float d, float w) { return sat((w - abs(d)) * u_res.y + 0.5); }   // line of half width w
float moment(float dur, float every) { float t = every > 0.0 ? mod(u_time, every) : u_time; return t / max(dur, 0.001); }
float poly_sd(vec2 p, float n, float r) { float a = atan(p.x, -p.y), k = TAU / n; return cos(floor(0.5 + a / k) * k - a) * length(p) - r; }
float star_sd(vec2 p, float n, float r, float inner) {
    float k = PI / n, a = mod(atan(p.x, -p.y), 2.0 * k) - k; vec2 q = length(p) * vec2(cos(a), abs(sin(a)));
    vec2 A = vec2(r, 0.0), B = inner * vec2(cos(k), sin(k)), e = B - A, w = q - A;
    float d = length(w - e * sat(dot(w, e) / dot(e, e)));
    return d * sign(e.x * w.y - e.y * w.x) * -1.0;
}

const vec3 DP[122] = vec3[](vec3(0.33,0.0,0.0),vec3(0.297,0.239,1.0),vec3(0.206,0.43,1.0),vec3(0.073,0.536,1.0),vec3(-0.073,0.536,1.0),vec3(-0.206,0.43,1.0),vec3(-0.297,0.239,1.0),vec3(-0.33,0.0,1.0),vec3(-0.297,-0.239,1.0),vec3(-0.206,-0.43,1.0),vec3(-0.073,-0.536,1.0),vec3(0.073,-0.536,1.0),vec3(0.206,-0.43,1.0),vec3(0.297,-0.239,1.0),vec3(0.33,-0.0,1.0),vec3(-0.2,-0.34,0.0),vec3(0.06,-0.55,1.0),vec3(0.06,0.55,1.0),vec3(-0.31,-0.26,0.0),vec3(-0.268,-0.405,1.0),vec3(-0.155,-0.511,1.0),vec3(-0.0,-0.55,1.0),vec3(0.155,-0.511,1.0),vec3(0.268,-0.405,1.0),vec3(0.31,-0.26,1.0),vec3(0.268,-0.115,1.0),vec3(-0.33,0.55,1.0),vec3(0.34,0.55,1.0),vec3(-0.293,-0.372,0.0),vec3(-0.183,-0.503,1.0),vec3(-0.013,-0.55,1.0),vec3(0.155,-0.495,1.0),vec3(0.257,-0.36,1.0),vec3(0.255,-0.194,1.0),vec3(0.149,-0.061,1.0),vec3(-0.02,-0.01,1.0),vec3(-0.02,-0.01,0.0),vec3(0.173,0.043,1.0),vec3(0.293,0.181,1.0),vec3(0.295,0.353,1.0),vec3(0.179,0.493,1.0),vec3(-0.012,0.55,1.0),vec3(-0.206,0.501,1.0),vec3(-0.33,0.366,1.0),vec3(0.17,0.55,0.0),vec3(0.17,-0.55,1.0),vec3(-0.34,0.24,1.0),vec3(0.36,0.24,1.0),vec3(0.28,-0.55,0.0),vec3(-0.24,-0.55,1.0),vec3(-0.28,-0.04,1.0),vec3(-0.273,-0.018,1.0),vec3(-0.12,-0.115,1.0),vec3(0.061,-0.12,1.0),vec3(0.219,-0.032,1.0),vec3(0.309,0.125,1.0),vec3(0.306,0.306,1.0),vec3(0.21,0.46,1.0),vec3(0.049,0.543,1.0),vec3(-0.131,0.531,1.0),vec3(-0.28,0.429,1.0),vec3(0.22,-0.54,0.0),vec3(-0.1,-0.3,1.0),vec3(-0.27,-0.02,1.0),vec3(-0.32,0.22,1.0),vec3(0.32,0.22,0.0),vec3(0.277,0.385,1.0),vec3(0.16,0.506,1.0),vec3(0.0,0.55,1.0),vec3(-0.16,0.506,1.0),vec3(-0.277,0.385,1.0),vec3(-0.32,0.22,1.0),vec3(-0.277,0.055,1.0),vec3(-0.16,-0.066,1.0),vec3(-0.0,-0.11,1.0),vec3(0.16,-0.066,1.0),vec3(0.277,0.055,1.0),vec3(0.32,0.22,1.0),vec3(-0.32,-0.55,0.0),vec3(0.33,-0.55,1.0),vec3(-0.06,0.55,1.0),vec3(0.27,-0.29,0.0),vec3(0.218,-0.137,1.0),vec3(0.083,-0.043,1.0),vec3(-0.083,-0.043,1.0),vec3(-0.218,-0.137,1.0),vec3(-0.27,-0.29,1.0),vec3(-0.218,-0.443,1.0),vec3(-0.083,-0.537,1.0),vec3(0.083,-0.537,1.0),vec3(0.218,-0.443,1.0),vec3(0.27,-0.29,1.0),vec3(0.32,0.26,0.0),vec3(0.277,0.405,1.0),vec3(0.16,0.511,1.0),vec3(0.0,0.55,1.0),vec3(-0.16,0.511,1.0),vec3(-0.277,0.405,1.0),vec3(-0.32,0.26,1.0),vec3(-0.277,0.115,1.0),vec3(-0.16,0.009,1.0),vec3(-0.0,-0.03,1.0),vec3(0.16,0.009,1.0),vec3(0.277,0.115,1.0),vec3(0.32,0.26,1.0),vec3(0.32,-0.22,0.0),vec3(0.277,-0.055,1.0),vec3(0.16,0.066,1.0),vec3(0.0,0.11,1.0),vec3(-0.16,0.066,1.0),vec3(-0.277,-0.055,1.0),vec3(-0.32,-0.22,1.0),vec3(-0.277,-0.385,1.0),vec3(-0.16,-0.506,1.0),vec3(-0.0,-0.55,1.0),vec3(0.16,-0.506,1.0),vec3(0.277,-0.385,1.0),vec3(0.32,-0.22,1.0),vec3(0.32,-0.22,0.0),vec3(0.27,0.04,1.0),vec3(0.1,0.32,1.0),vec3(-0.22,0.54,1.0));
const int DS[11] = int[](0,15,18,28,44,48,61,78,81,105,122);
float digit(vec2 q, int g) {
    float d = 9.0;
    for (int i = DS[g] + 1; i < DS[g + 1]; i++) if (DP[i].z > 0.5) d = min(d, seg(q, DP[i - 1].xy, DP[i].xy));
    return d;
}

float clock_digit(vec2 q, int g) {
    int bits[10] = int[](63, 6, 91, 79, 102, 109, 125, 7, 127, 111); int b = bits[g]; float d = 9.0;
    vec2 P[6] = vec2[](vec2(-0.3, -0.55), vec2(0.3, -0.55), vec2(0.3, 0.0), vec2(0.3, 0.55), vec2(-0.3, 0.55), vec2(-0.3, 0.0));
    for (int i = 0; i < 6; i++) if ((b & (1 << i)) != 0) d = min(d, seg(q, P[i], P[(i + 1) % 6]));
    if ((b & 64) != 0) d = min(d, seg(q, P[5], P[2]));
    return d;
}
vec3 effect(vec2 uv) {
    vec3 col = tex(uv); float t = (u_time - p_begin) / p_interval;
    if (t < 0.0 || t >= float(p_start_at) + 0.6) return col;
    int n = p_start_at - int(floor(t)); float f = fract(t);
    vec2 q = rel(uv, vec2(p_center_x, p_center_y)) / p_radius;
    col = mix(col, col * 0.25, p_dim);
    float scale = 1.0;
    if (p_style == 2) scale = 1.0 + 1.2 * exp(-f * 12.0) - 0.3 * smoothstep(0.75, 1.0, f);
    if (p_style == 1) scale = 1.0 + 0.15 * f;
    vec2 z = q / scale; float d = 9.0;
    if (n <= 0) { d = seg(z, vec2(0.0, -0.5), vec2(0.0, 0.15)); d = min(d, length(z - vec2(0.0, 0.52))); }
    else if (n < 10) d = p_style == 3 ? clock_digit(z, n) : digit(z, n);
    else if (p_style == 3) d = min(clock_digit(z + vec2(0.45, 0.0), n / 10), clock_digit(z - vec2(0.45, 0.0), n % 10));
    else d = min(digit(z + vec2(0.45, 0.0), n / 10), digit(z - vec2(0.45, 0.0), n % 10));
    float dd = d * scale * p_radius;
    if (p_style == 0) {
        vec3 old = vec3(luma(col)) * vec3(1.15, 1.05, 0.88);
        col = mix(col, old, 0.75);
        float r = length(q), a = fract((atan(q.x, -q.y)) / TAU);
        col *= 1.0 - 0.35 * step(a, f) * step(r, 1.3);
        col = mix(col, p_color, ink((abs(r - 1.15) - 0.015) * p_radius) * 0.9 + ink((abs(r - 1.0) - 0.008) * p_radius) * 0.7);
        col = mix(col, p_color, ink(min(abs(q.x), abs(q.y)) * p_radius - 0.0018) * 0.55);
        col = mix(col, vec3(0.05), ink(dd - p_radius * 0.14));
        col = mix(col, p_color, ink(dd - p_radius * 0.085));
        col += (hash21(floor(uv * u_res / (2.0 * u_scale + 1.0)) + floor(u_time * 24.0)) - 0.5) * 0.12;
        col *= 0.92 + 0.08 * hash11(floor(u_time * 18.0));
    } else if (p_style == 1) {
        float fade = smoothstep(1.0, 0.7, f) * smoothstep(0.0, 0.08, f);
        col = screen(col, p_color * (gl(dd, p_radius * 0.14) * 0.9 + gl(length(q) - 1.1 - f * 0.4, 0.05) * (1.0 - f)) * fade);
        col = mix(col, mix(p_color, vec3(1.0), 0.8), ink(dd - p_radius * 0.035) * fade);
    } else if (p_style == 2) {
        float fade = 1.0 - smoothstep(0.8, 1.0, f);
        col = mix(col, vec3(0.05), ink(dd - p_radius * 0.2 * scale) * fade);
        col = mix(col, vec3(1.0), ink(dd - p_radius * 0.15 * scale) * fade);
        col = mix(col, p_color * (1.1 - 0.35 * sat(z.y + 0.4)), ink(dd - p_radius * 0.085 * scale) * fade);
    } else {
        float box = max(abs(q.x) - 1.2, abs(q.y) - 0.85);
        col = mix(col, vec3(0.03, 0.04, 0.05), ink(box * p_radius) * 0.9);
        float ghost = n < 10 ? clock_digit(z, 8) : min(clock_digit(z + vec2(0.45, 0.0), 8), clock_digit(z - vec2(0.45, 0.0), 8));
        col = mix(col, p_color * 0.15, ink(ghost * p_radius - p_radius * 0.07));
        float on = n <= 0 ? step(0.5, fract(u_time * 4.0)) : 1.0;
        col = mix(col, p_color, ink(dd - p_radius * 0.07) * on);
        col = screen(col, p_color * gl(dd, p_radius * 0.15) * 0.35 * on);
    }
    return col;
}
