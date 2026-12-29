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

vec2 target(float a) {
    if (p_draws == 0) { float k = PI / 5.0, b = mod(a + PI * 0.5, 2.0 * k) - k; return vec2(cos(a), sin(a)) * mix(1.0, 0.42, pow(abs(b) / k, 1.0)) ; }
    if (p_draws == 1) { vec2 d = vec2(cos(a), sin(a)); return d / max(abs(d.x), abs(d.y)) * 0.78; }
    if (p_draws == 2) return vec2(16.0 * pow(sin(a), 3.0), -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))) / 16.0;
    if (p_draws == 3) return vec2(cos(a), sin(a)) * (0.7 + 0.3 * cos(6.0 * a));
    return vec2(cos(a), sin(2.0 * a) * 0.45);
}
vec3 effect(vec2 uv) {
    vec2 q = rel(uv, vec2(p_center_x, p_center_y)) / p_radius; vec3 col = tex(uv);
    if (dot(q, q) > 4.0) return col;
    // Fourier series of the shape, strongest terms first
    vec2 C[25]; float n[25]; int used = 0;
    for (int m = 0; m < p_circles; m++) {
        int k = (m % 2 == 0) ? -(m / 2 + 1) : (m / 2 + 1); if (m == 0) k = 1; else if (m == 1) k = -1; else k = (m % 2 == 0) ? (m / 2 + 1) : -(m / 2 + 1);
        vec2 s = vec2(0.0);
        for (int i = 0; i < 64; i++) { float a = float(i) / 64.0 * TAU; s += rot(float(k) * a) * target(a); }
        C[m] = s / 64.0; n[m] = float(k); used = m + 1;
    }
    float now = u_time / p_period * TAU, px = 1.0 / (p_radius * u_res.y), w = 0.0028 * p_width / p_radius;
    float trace = 1e3, glow_ = 0.0; vec2 prev = vec2(0.0); float drawn = min(now, TAU);
    for (int i = 0; i <= 100; i++) {
        float back = float(i) / 100.0, a = now - back * drawn; vec2 s = vec2(0.0);
        for (int m = 0; m < used; m++) s += rot(-n[m] * a) * C[m];
        if (i > 0) { float d = seg(q, prev, s); float fade = 1.0 - back * 0.7;
            trace = min(trace, d + (1.0 - fade) * w * 0.8); glow_ = max(glow_, gl(d, w * 5.0) * fade); }
        prev = s;
    }
    vec2 at = vec2(0.0); float ring = 1e3, arm = 1e3;
    for (int m = 0; m < used; m++) {
        vec2 v = rot(-n[m] * now) * C[m]; float r = length(v);
        if (r > 0.006) { ring = min(ring, abs(length(q - at) - r)); arm = min(arm, seg(q, at, at + v)); }
        at += v;
    }
    col = mix(col, vec3(1.0), sat(1.0 - ring / px) * 0.45 * p_arms + sat(1.2 - arm / px) * 0.85 * p_arms);
    col = screen(col, p_color * glow_ * 0.6);
    col = mix(col, p_color, sat((w - trace) / px + 0.5) * step(0.001, drawn));
    return mix(col, vec3(1.0), sat((w * 2.2 - length(q - at)) / px + 0.5));
}
