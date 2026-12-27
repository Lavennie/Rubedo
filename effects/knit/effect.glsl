vec3 effect(vec2 uv) {
    float s = max(4.0, p_size * u_scale); vec2 p = uv * u_res / s, n = floor(p), f = fract(p) - 0.5;
    float k = float(p_colors - 1);
    vec3 c = floor(src((n + 0.5) * s / u_res) * k + 0.5) / k;
    if (p_style == 1) {
        float x = abs(f.x) - 0.22, y = f.y + (abs(f.x) - 0.22) * 0.9;
        float yarn = 1.0 - smoothstep(0.16, 0.24, abs(x + y * 0.35));
        return c * (0.6 + 0.45 * yarn + 0.1 * sin((f.x + f.y) * 30.0) * p_thread);
    }
    if (p_style == 2) {
        float r = length(f), stud = sat((0.3 - r) * s + 0.5);
        float shade = 1.0 + stud * dot(f, vec2(-0.6, -0.6)) - sat(1.0 - abs(r - 0.3) * s) * dot(f, vec2(0.9, 0.9));
        float edge_ = max(abs(f.x), abs(f.y));
        return c * shade * (1.0 - 0.45 * smoothstep(0.44, 0.5, edge_)) + 0.06 * stud;
    }
    if (p_style == 3) {
        vec2 a = abs(f); float d = a.x + a.y;
        float facet = 0.75 + 0.5 * hash21(n * 3.0 + floor(vec2(atan(f.y, f.x) * 1.91, d * 4.0)));
        return mix(c * 0.25, c * facet + pow(sat(1.0 - length(f + 0.13) * 4.0), 2.0), sat((0.5 - d) * s + 0.5));
    }
    float d1 = abs(f.x - f.y) * 0.707, d2 = abs(f.x + f.y) * 0.707, r = max(abs(f.x), abs(f.y));
    float stitch = max(sat((0.13 - d1) * s + 0.5), sat((0.13 - d2) * s + 0.5)) * sat((0.45 - r) * s + 0.5);
    float twist = 0.85 + 0.2 * sin((f.x - f.y) * 26.0) * p_thread + (d1 < d2 ? 0.08 : -0.08);
    float weave = 0.93 + 0.07 * step(0.0, sin(p.x * TAU * 4.0) * sin(p.y * TAU * 4.0));
    return mix(p_cloth * weave, c * twist, stitch);
}
