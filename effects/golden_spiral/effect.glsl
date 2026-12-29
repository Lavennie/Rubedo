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
    vec2 q = rel(uv, vec2(p_center_x, p_center_y)) / p_radius; vec3 col = tex(uv);
    float r = length(q); if (r > 1.25) return col;
    float k = p_grow > 0.0 ? sat(u_time / p_grow) : 1.0, px = 1.0 / (p_radius * u_res.y);
    float n = float(p_count), spacing = 1.0 / sqrt(n);
    float lo = max(0.0, pow(max(r - spacing * 3.0, 0.0), 2.0) * n - 2.0), hi = pow(r + spacing * 3.0, 2.0) * n + 2.0;
    for (int i = int(lo); i < min(int(hi), p_count); i++) {
        float f = float(i) + 0.5, rr = sqrt(f / n); if (rr < p_hollow) continue;
        float born = sat((k * 1.25 - f / n) * 4.0); if (born <= 0.0) continue;
        float a = float(i) * radians(p_angle) + t_spin * TAU;
        vec2 e = rot(-a) * (q - vec2(cos(a), sin(a)) * rr); e = vec2(e.x, e.y);
        float s = spacing * 0.95 * p_size * (0.45 + 0.75 * rr) * born, d;
        if (p_shape == 0) d = length(e) - s * 0.8;
        else if (p_shape == 1) { vec2 z = e / vec2(1.7, 0.7); d = (length(z) - s * 0.9) * 0.9; }
        else if (p_shape == 2) { vec2 z = rot(0.7854) * e; d = max(abs(z.x), abs(z.y)) - s * 0.7; }
        else if (p_shape == 3) d = poly_sd(rot(1.5708) * e, 3.0, s * 0.62);
        else d = abs(length(e) - s * 0.75) - s * 0.2;
        if (d > px) continue;
        vec3 c = mix(mix(p_color, p_color2, rr), hsv2rgb(vec3(float(i) / n * 3.0 + u_time * 0.1, 0.7, 1.0)), p_rainbow);
        c *= 0.85 + 0.35 * sat(0.5 - e.y / (s * 2.0 + 1e-4));
        col = mix(col, c, sat(0.5 - d / px));
    }
    return col;
}
