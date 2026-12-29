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

vec3 effect(vec2 uv) {
    vec2 p = uv * vec2(aspect(), 1.0); float W = aspect();
    vec3 col = tex(uv); int kind = p_flower < 2 ? 7 : p_flower == 2 ? 5 : p_flower == 3 ? 6 : p_flower == 4 ? 9 : 5;
    float cell = 0.105 * p_size; vec2 base = floor(p / cell);
    for (int layer = 0; layer < 2; layer++) {
        for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) {
            vec2 id = base + vec2(i, j); vec2 h = hash22(id + float(layer) * 41.0);
            vec2 c = (id + 0.2 + 0.6 * h) * cell;
            float dx = min(c.x, W - c.x), dy = min(c.y, 1.0 - c.y), d;
            if (p_layout == 0) d = min(dx, dy);
            else if (p_layout == 1) d = length(vec2(dx, dy)) * 0.62;
            else if (p_layout == 2) d = dy;
            else if (p_layout == 3) d = dx;
            else d = min(length(c), length(c - vec2(W, 1.0))) * 0.55;
            float limit = 0.11 * p_depth * (0.55 + 0.9 * hash21(id * 1.7 + float(layer)));
            if (d > limit) continue;
            float k = p_grow > 0.0 ? sat((u_time / p_grow - hash21(id + 5.0) * 0.6) * 2.5) : 1.0;
            k *= 1.0 - 0.45 * sat(d / limit);
            float s = cell * (layer == 0 ? 1.15 : 0.95) * (0.7 + 0.6 * hash21(id + 9.0 + float(layer))) * (k + 0.15 * sin(k * PI));
            if (s < 0.002) continue;
            vec2 q = rot(h.x * TAU + sin(t_sway * 2.0 + h.y * 9.0) * 0.12) * (p - c) / s;
            if (dot(q, q) > 2.6) continue;
            col *= 1.0 - p_shade * 0.45 * sat(1.3 - length(q - vec2(0.12, 0.2))) * (layer == 0 ? 1.0 : 0.5);
            vec3 sp = sprite(kind, q, 1.4 / (s * u_res.y), h.y, u_time);
            float bright = 0.86 + 0.28 * hash21(id + 3.0);
            vec3 body = mix(p_color * bright, p_color2, p_flower < 2 ? sp.y : sp.y);
            col = mix(col, body * (0.6 + 0.4 * sp.z), sp.x);
        }
    }
    for (int i = 0; i < 26; i++) {
        if (float(i) >= p_petals * 26.0) break;
        float f = float(i); vec2 h = hash22(vec2(f, 8.0));
        vec2 c = vec2(fract(h.x + sin(u_time * 0.5 + f) * 0.03) * W, fract(h.y + u_time * (0.05 + 0.05 * h.x)) * 1.2 - 0.1);
        float s = 0.018 * p_size * (0.6 + h.y);
        vec2 q = rot(u_time * (h.x - 0.5) * 3.0 + f) * (p - c) / s; q.x *= 1.0 + 0.8 * abs(sin(u_time * 2.0 + f));
        float a = sat(0.5 - (length(q * vec2(1.0, 1.7)) - 1.0) * s * u_res.y * 0.6);
        col = mix(col, mix(p_color, vec3(1.0), 0.15 + 0.2 * sat(q.x)), a);
    }
    return col;
}
