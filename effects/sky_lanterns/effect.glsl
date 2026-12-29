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
    vec3 col = tex(uv);
    col = mix(col, col * vec3(0.33, 0.36, 0.62) + vec3(0.02, 0.01, 0.06), p_night);
    vec2 p = uv * vec2(aspect(), 1.0);
    for (int i = 0; i < p_count; i++) {
        float f = float(i), depth = 0.3 + 0.7 * pow((f + 0.5) / float(p_count), 1.5); vec2 h = hash22(vec2(f, 7.0));
        float y = fract(h.y - t_speed * (0.35 + depth * 0.4)) * 1.35 - 0.17;
        float x = h.x * aspect() + sin(u_time * 0.6 + f) * 0.035 * p_sway;
        float s = 0.048 * p_size * depth;
        vec2 q = rot(sin(u_time * 0.8 + f * 2.0) * 0.12 * p_sway) * (p - vec2(x, y)) / s;
        if (dot(q, q) > 30.0) continue;
        float m = energy(vec2(x / aspect(), sat(y)), 1.0); if (m < 0.05) continue;
        float fl = 0.85 + 0.15 * noise(vec2(u_time * 7.0, f));
        col = screen(col, p_color * gl(length(q), 2.0) * 0.45 * p_glow_amount * fl * depth * m);
        float wide = 0.72 - 0.2 * sat(q.y * 0.5 + 0.5);
        float body = max(abs(q.x) - wide * sqrt(sat(1.0 - pow(min(q.y + 0.15, 0.0) / 0.95, 4.0))), abs(q.y) - 1.0);
        vec3 paper = mix(p_color * 0.75, p_color2, sat(gl(length((q - vec2(0.0, 0.75)) * vec2(1.0, 0.7)), 0.95)) * fl);
        paper *= 0.82 + 0.18 * cos(q.x / wide * 1.4) - 0.07 * step(0.9, fract(q.x * 2.4 + 0.5));
        float a = sat(0.5 - body * s * u_res.y) * m;
        col = mix(col, paper * (0.6 + 0.4 * depth), a * (0.75 + 0.25 * depth));
        col = screen(col, vec3(1.0, 0.95, 0.7) * gl(length((q - vec2(0.0, 1.0)) * vec2(1.6, 2.8)), 0.55) * fl * m);
    }
    return col;
}
