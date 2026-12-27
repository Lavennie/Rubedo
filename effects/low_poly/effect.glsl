vec2 pointat(vec2 g) { return g + (vec2(hash21(g), hash21(g + 37.0)) - 0.5) * p_jitter * 0.8 + 0.15 * vec2(sin(t_speed * TAU + hash21(g) * 9.0), cos(t_speed * TAU + hash21(g + 3.0) * 9.0)) * step(0.0001, t_speed); }
float side(vec2 a, vec2 b, vec2 p) { return (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x); }
float seg(vec2 a, vec2 b, vec2 p) { vec2 d = b - a; return length(p - a - d * sat(dot(p - a, d) / dot(d, d))); }
vec3 effect(vec2 uv) {
    float s = max(6.0, p_size * u_scale); vec2 p = uv * u_res / s, n = floor(p);
    for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
        vec2 g = n + vec2(i, j);
        vec2 a = pointat(g), b = pointat(g + vec2(1, 0)), c = pointat(g + vec2(1, 1)), d = pointat(g + vec2(0, 1));
        for (int t = 0; t < 2; t++) {
            vec2 u = a, v = t == 0 ? b : c, w = t == 0 ? c : d;
            if (side(u, v, p) >= 0.0 && side(v, w, p) >= 0.0 && side(w, u, p) >= 0.0) {
                vec2 m = (u + v + w) / 3.0;
                vec3 col = src(m * s / u_res) * (1.0 + (hash21(m * 13.0) - 0.5) * p_shade);
                float line = sat(1.2 * u_scale - min(min(seg(u, v, p), seg(v, w, p)), seg(w, u, p)) * s + 0.5);
                return mix(col, p_color, line * p_wire);
            }
        }
    }
    return tex(uv);
}
