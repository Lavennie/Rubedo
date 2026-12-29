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

float digit(vec2 q, int g) {
    int bits[10] = int[](63, 6, 91, 79, 102, 109, 125, 7, 127, 111); int b = bits[g]; float d = 9.0;
    vec2 P[6] = vec2[](vec2(-0.3, -0.55), vec2(0.3, -0.55), vec2(0.3, 0.0), vec2(0.3, 0.55), vec2(-0.3, 0.55), vec2(-0.3, 0.0));
    for (int i = 0; i < 6; i++) if ((b & (1 << i)) != 0) d = min(d, seg(q, P[i], P[(i + 1) % 6]));
    if ((b & 64) != 0) d = min(d, seg(q, P[5], P[2]));
    return d;
}
float timecode(vec2 q) {
    int s = int(u_time) + (p_style == 2 ? 3 * 3600 + 14 * 60 + 7 : 0), fr = int(fract(u_time) * 24.0);
    int V[8] = int[](s / 36000 % 10, s / 3600 % 10, s / 600 % 6, s / 60 % 10, s / 10 % 6, s % 10, fr / 10, fr % 10);
    float d = 9.0;
    for (int i = 0; i < 8; i++) d = min(d, digit(q - vec2(float(i) + float(i / 2) * 0.55, 0.0), V[i]));
    for (int k = 1; k < 4; k++) { float x = float(k) * 2.55 - 0.78; d = min(d, min(length(q - vec2(x, -0.2)), length(q - vec2(x, 0.2)))); }
    return d;
}
vec3 effect(vec2 uv) {
    float A = aspect(); vec2 p = uv * vec2(A, 1.0);
    vec2 jit = vec2(noise(vec2(u_time * 1.7, 1.0)) - 0.5, noise(vec2(u_time * 1.9, 9.0)) - 0.5) * 0.025 * p_zoom;
    vec3 col = src((uv - 0.5) / (1.0 + 0.03 * p_zoom) + 0.5 + jit);
    if (p_style == 1) { col = mix(col, vec3(luma(col)), 0.25) * vec3(1.03, 1.0, 0.95); col *= 0.93 + 0.07 * sin(uv.y * u_res.y / max(u_scale, 0.3) * 1.6); }
    if (p_style == 2) { col = vec3(luma(src(uv + vec2(0.0015, 0.0)))) * vec3(0.82, 0.95, 0.85); col += (hash21(floor(p * 240.0) + floor(u_time * 12.0)) - 0.5) * 0.16; col *= 0.9 + 0.1 * step(0.5, fract(uv.y * 180.0)); col *= 1.0 - 0.6 * pow(length(uv - 0.5) * 1.25, 3.0); }
    float m = 0.0, red = 0.0, w = 0.0022;
    vec2 q = abs(p - vec2(A, 1.0) * 0.5), half_ = vec2(A, 1.0) * 0.5 - 0.05;
    if (p_style != 2 && p_style != 3) m = max(m, ink(max(abs(max(q.x - half_.x, q.y - half_.y)) - w, -min(q.x - half_.x + 0.09, q.y - half_.y + 0.09))));
    float blink = step(0.5, fract(u_time));
    if (p_style <= 2) {
        red = ink(length(p - vec2(0.11, 0.11)) - 0.018) * blink;
        vec2 z = (p - vec2(0.155, 0.11)) / 0.03;
        float t_ = min(min(seg(z, vec2(0.0, -0.55), vec2(0.0, 0.55)), seg(z, vec2(0.0, -0.55), vec2(0.45, -0.3))), min(seg(z, vec2(0.45, -0.3), vec2(0.0, -0.02)), seg(z, vec2(0.0, -0.02), vec2(0.5, 0.55))));
        vec2 e = z - vec2(0.9, 0.0); t_ = min(t_, min(seg(e, vec2(0.0, -0.55), vec2(0.0, 0.55)), min(seg(e, vec2(0.0, -0.55), vec2(0.45, -0.55)), min(seg(e, vec2(0.0, 0.0), vec2(0.35, 0.0)), seg(e, vec2(0.0, 0.55), vec2(0.45, 0.55))))));
        vec2 c = z - vec2(1.8, 0.0); t_ = min(t_, min(seg(c, vec2(0.0, -0.55), vec2(0.0, 0.55)), min(seg(c, vec2(0.0, -0.55), vec2(0.45, -0.55)), seg(c, vec2(0.0, 0.55), vec2(0.45, 0.55)))));
        m = max(m, ink((t_ - 0.09) * 0.03));
        m = max(m, ink((timecode((p - vec2(p_style == 2 ? 0.11 : A * 0.5 - 0.155, 0.9)) / 0.032) - 0.085) * 0.032));
    }
    if (p_style <= 1 || p_style == 4) {
        vec2 b = p - vec2(A - 0.14, 0.11);
        m = max(m, ink(abs(max(abs(b.x) - 0.045, abs(b.y) - 0.02)) - w));
        m = max(m, ink(max(abs(b.x - 0.052) - 0.005, abs(b.y) - 0.009)));
        m = max(m, ink(max(max(-0.038 - b.x, b.x - (-0.038 + 0.076 * p_battery)), abs(b.y) - 0.013)) * step(0.3, fract(b.x / 0.0255 + 0.55)));
        m = max(m, ink(max(min(q.x, q.y) - w * 0.6, max(q.x, q.y) - 0.035)));
    }
    if (p_style == 2) for (int i = 0; i < 2; i++) m = max(m, ink((digit((p - vec2(A - 0.13 + float(i) * 0.04, 0.11)) / 0.03, i == 0 ? 0 : 3) - 0.09) * 0.03));
    if (p_style == 3) {
        vec2 g = abs(fract(uv * 3.0 + 0.5) - 0.5) / 3.0 * vec2(A, 1.0);
        m = max(m, ink(min(g.x, g.y) - 0.0009) * 0.45 * step(0.05, min(uv.x, 1.0 - uv.x)) * step(0.05, min(uv.y, 0.8 - uv.y)));
        col *= 1.0 - 0.55 * step(0.83, uv.y);
        vec2 b = p - vec2(A * 0.5, 0.915);
        m = max(m, ink(abs(length(b) - 0.055) - 0.004)); m = max(m, ink(length(b) - 0.045));
        m = max(m, ink(abs(length(p - vec2(A * 0.5 + 0.2, 0.915)) - 0.022) - w));
        m = max(m, ink(max(abs(p.x - A * 0.5 + 0.2) - 0.025, abs(p.y - 0.915) - 0.025)) * 0.8);
        col += exp(-mod(u_time, 3.0) * 14.0) * step(1.0, u_time) * 0.45;
    }
    if (p_style == 4) {
        vec2 c = p - vec2(A, 1.0) * 0.5; float roll = (noise(vec2(u_time * 0.6, 3.0)) - 0.5) * 0.25; c = rot(roll) * c;
        for (int i = -2; i <= 2; i++) { vec2 e = c - vec2(0.0, float(i) * 0.09 + (noise(vec2(u_time * 0.5, 5.0)) - 0.5) * 0.06);
            m = max(m, ink(max(abs(e.y) - w * 0.6, max(0.07 - abs(e.x), abs(e.x) - (i == 0 ? 0.3 : 0.15))))); }
        for (int i = 0; i < 3; i++) m = max(m, ink((digit((p - vec2(0.09 + float(i) * 0.035, 0.5)) / 0.028, (int(u_time * 3.0) / (i == 0 ? 100 : i == 1 ? 10 : 1) + (i == 0 ? 1 : i == 1 ? 2 : 0)) % 10) - 0.09) * 0.028));
    }
    col = mix(col, p_color, sat(m) * p_opacity);
    return mix(col, vec3(1.0, 0.12, 0.1), red * p_opacity);
}
