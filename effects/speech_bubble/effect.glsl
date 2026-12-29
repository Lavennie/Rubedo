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

float body(vec2 q, float t) {
    float r = length(q), a = atan(q.y, q.x);
    if (p_shape == 5) return max(abs(q.x) - 1.0, abs(q.y) - 0.82);
    if (p_shape == 6) { vec2 z = abs(q); return max(max(z.x - 1.05, z.y - 0.88), (z.x + z.y - 1.6) * 0.707); }
    if (p_shape == 7) return sd_heart(q * vec2(0.62, 0.66) + vec2(0.0, -0.03)) * 1.5;
    if (p_shape == 8) return r - 0.95 - 0.14 * abs(sin(a * 5.0 + sin(t) * 0.3));
    if (p_shape == 9) { float k = (a / TAU + 0.5) * 24.0; return r - mix(1.35, 0.98, sat(abs(fract(k) - 0.5) * 2.0 + 0.25 * hash11(mod(floor(k), 24.0)))); }
    if (p_shape == 1) { float n = 17.0, k = (a / TAU + 0.5) * n, i = floor(k);
        float spike = 1.12 + 0.3 * hash11(mod(i, n) + floor(t * 8.0) * 0.21); return r - mix(spike, 0.92, 1.0 - pow(abs(fract(k) - 0.5) * 2.0, 0.8)); }
    if (p_shape == 2) { float d = r - 0.86; for (int i = 0; i < 13; i++) { float b = float(i) / 13.0 * TAU; d = min(d, length(q - vec2(cos(b), sin(b)) * 0.82) - 0.28); } return d; }
    if (p_shape == 4) return r - 1.0 - 0.06 * sin(a * 16.0 + t * 6.0);
    return r - 1.0;
}
vec3 effect(vec2 uv) {
    float k = p_pop > 0.0 ? sat(u_time / p_pop) : 1.0; k = k + 0.2 * sin(k * PI);
    vec3 col = tex(uv); if (k < 0.01) return col;
    vec2 c = vec2(p_center_x * aspect(), p_center_y), p = uv * vec2(aspect(), 1.0), tip = vec2(p_tail_x * aspect(), p_tail_y);
    vec2 size = vec2(p_radius * p_wide, p_radius) * k, q = (p - c) / size;
    float d = body(q, u_time) * min(size.x, size.y);
    vec2 to = tip - c; float len = max(length(to), 1e-3); vec2 dir = to / len, z = p - c;
    if (p_shape == 2) { for (int i = 0; i < 3; i++) { float f = 0.6 + 0.19 * float(i); vec2 at = c + to * f; d = min(d, length(p - at) - p_radius * (0.2 - 0.055 * float(i)) * k); } }
    else if (p_shape != 5) { float s = dot(z, dir), w = dot(z, vec2(-dir.y, dir.x)); float half_ = p_radius * 0.3 * k * sat(1.0 - s / len);
        d = min(d, max(abs(w) - half_, max(-s, s - len)) * 0.9); }
    float lw = 0.0045 * p_line;
    col = mix(col, col * 0.6, sat(1.0 - (length((p - c - vec2(0.012, 0.016)) / size) - 1.0) * 8.0) * 0.5 * step(0.001, d));
    col = mix(col, p_color, ink(d));
    float on = stroke(d, lw);
    if (p_shape == 3) on *= step(0.45, fract(atan(q.y, q.x) / TAU * 30.0));
    return mix(col, p_edge, on * step(0.001, p_line));
}
