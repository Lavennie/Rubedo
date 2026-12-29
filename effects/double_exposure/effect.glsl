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

vec3 world(vec2 uv) {
    float t = t_speed; vec2 p = uv * vec2(aspect(), 1.0) / p_size;
    if (p_fill == 0) { float n = fbm(p * 3.0 + vec2(fbm(p * 5.0 - t * 0.1), t * 0.05)), n2 = fbm(p * 6.0 + 9.0);
        vec3 c = vec3(0.015, 0.01, 0.05) + p_color * pow(n, 2.2) * 1.8 + p_color2 * pow(n2, 3.0) * 2.0;
        vec2 g = p * 60.0; c += gl(length(fract(g) - 0.2 - 0.6 * hash22(floor(g))), 0.1) * step(0.9, hash21(floor(g))) * (0.6 + 0.4 * sin(t * 6.0 + hash21(floor(g)) * 40.0)); return c; }
    if (p_fill == 1) { vec3 c = mix(p_color2, p_color, uv.y * 0.8);
        for (int l = 0; l < 4; l++) { float fl = float(l), w = 0.16 - fl * 0.022, x = p.x + t * 0.03 * (fl + 1.0) + fl * 0.37, i = floor(x / w);
            float best = 0.0; for (int k = -1; k <= 1; k++) { float id = i + float(k); float h = hash11(id + fl * 40.0); float cx = (id + 0.5 + (h - 0.5) * 0.5) * w;
                float top = 0.25 + fl * 0.19 + h * 0.16, depth = uv.y - top; if (depth < 0.0) continue;
                float half_ = w * 0.52 * min(depth * 2.6, 1.0) * (0.65 + 0.35 * fract(depth * 17.0 + h)); best = max(best, sat((half_ - abs(x - cx)) * u_res.y)); }
            best = max(best, step(0.62 + fl * 0.12, uv.y));
            c = mix(c, p_color * (0.5 - fl * 0.12), best); } return c; }
    if (p_fill == 2) { vec3 c = vec3(0.01, 0.015, 0.05) + p_color * 0.12 * (1.0 - uv.y);
        for (int l = 0; l < 3; l++) { vec2 g = p * (9.0 + float(l) * 8.0) + vec2(t * 0.1 * float(l + 1), 0.0); vec2 id = floor(g), h = hash22(id + float(l) * 9.0);
            float r = length(fract(g) - 0.3 - 0.4 * h); vec3 tint = mix(mix(p_color, p_color2, h.x), vec3(1.0, 0.8, 0.45), step(0.55, h.y));
            c += tint * (smoothstep(0.3, 0.26, r) * 0.45 + gl(r, 0.09)) * step(0.45, hash21(id)) * (0.75 + 0.25 * sin(t * 3.0 + h.x * 20.0)); } return c; }
    if (p_fill == 3) { float n = fbm(p * vec2(5.0, 3.0) + vec2(0.0, t * 3.0)), n2 = fbm(p * vec2(11.0, 7.0) + vec2(0.0, t * 5.0)); float h = sat(n * 1.5 + n2 * 0.6 - 0.95 + uv.y * 0.9);
        return sat(vec3(h * 2.4, h * h * 1.7, pow(h, 4.0) * 1.2)); }
    if (p_fill == 4) { float w = fbm(p * vec2(3.0, 9.0) + vec2(t * 0.4, -t)), w2 = fbm(p * vec2(7.0, 22.0) - vec2(t, t * 0.6));
        return mix(p_color * 0.25, p_color, sat(w * 1.6 - 0.3)) + vec3(0.9, 0.97, 1.0) * smoothstep(0.66, 0.85, w2) * 0.7 + p_color2 * pow(sat(1.0 - uv.y), 3.0); }
    if (p_fill == 5) { vec3 c = p_color * 0.2; vec2 g = p * 9.0 + vec2(0.0, t * 0.4); vec2 base = floor(g);
        for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) { vec2 id = base + vec2(i, j), h = hash22(id); vec2 q = rot(h.x * 6.0 + t * (h.y - 0.5)) * (g - id - 0.2 - 0.6 * h) / (0.55 + 0.3 * h.y);
            if (dot(q, q) > 1.4) continue; vec3 sp = sprite(h.x > 0.5 ? 5 : 6, q, 1.4 * 9.0 / (0.6 * u_res.y * p_size), h.y, u_time);
            c = mix(c, mix(mix(p_color2, p_color, step(0.7, h.y)), vec3(1.0, 0.85, 0.3), sp.y) * (0.6 + 0.4 * sp.z), sp.x); } return c; }
    float n = fbm(p * 2.5 + vec2(t * 0.2, 0.0) + fbm(p * 5.0) * 0.6); return mix(p_color, vec3(1.0, 0.97, 0.95), smoothstep(0.42, 0.72, n)) + p_color2 * pow(sat(uv.y), 3.0) * 0.6;
}
vec3 effect(vec2 uv) {
    vec3 col = tex(uv); float l = luma(col), m;
    if (p_where == 0) m = smoothstep(p_threshold + p_soft, p_threshold - p_soft, l);
    else if (p_where == 1) m = smoothstep(p_threshold - p_soft, p_threshold + p_soft, l);
    else if (p_where == 2) m = energy(uv, 0.0);
    else return mix(col, screen(col, world(uv) * 0.8), p_amount);
    if (m <= 0.0) return col;
    return mix(col, world(uv) + col * 0.12, sat(m * p_amount));
}
