vec3 effect(vec2 uv) {
    vec3 c = tex(uv); if (p_count == 0) return c;
    float cell = sqrt(aspect() / float(p_count)), s = p_size * u_scale / u_res.y, t = t_speed * TAU;
    vec2 q = uv * vec2(aspect(), 1.0) / cell, n = floor(q); vec3 light = vec3(0.0);
    for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) {
        vec2 id = n + vec2(i, j), h = hash22(id); float h2 = hash21(id + 9.0);
        vec2 pos = id + h + 0.45 * vec2(sin(t * (1.0 + h2) + h.x * TAU), cos(t * (0.7 + h.y) + h2 * TAU));
        float d = length(q - pos) * cell, k = 0.5 + 0.5 * sin(t * 6.0 * (0.5 + h2) + h.x * 20.0);
        light += p_color * k * (sat((s - d) * u_res.y + 0.5) + p_glow * exp(-d * d / (s * s * 8.0)) * 0.6);
    }
    return c + light * energy(uv, 1.0);
}
