vec3 effect(vec2 uv) {
    float s = max(4.0, p_size * u_scale); vec2 p = uv * u_res / s, n = floor(p);
    float best = 9.0, second = 9.0; vec2 at = vec2(0.0), off = vec2(0.0);
    for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
        vec2 g = n + vec2(i, j), o = g + 0.5 + (hash22(g) - 0.5) * p_irregular * 0.9;
        float d = length(o - p);
        if (d < best) { second = best; best = d; at = o; off = p - o; } else if (d < second) second = d;
    }
    vec3 c = src(at * s / u_res) * (0.9 + 0.2 * hash21(at * 7.0));
    c *= 1.0 + p_bevel * dot(off, vec2(-0.7, -0.7));
    return mix(p_grout, c, smoothstep(p_gap * 0.5, p_gap * 0.5 + 0.06, second - best));
}
