vec3 effect(vec2 uv) {
    vec3 c = tex(uv); if (p_count == 0) return c;
    int kinds[15] = int[](13, 2, 1, 3, 4, 15, 34, 35, 30, 36, 43, 41, 42, 46, 44);
    float cell = sqrt(aspect() / float(p_count)), s = p_size * u_scale / u_res.y;
    vec2 q = uv * vec2(aspect(), 1.0) / cell, n = floor(q); vec3 light = vec3(0.0);
    int R = int(clamp(ceil(s * 1.6 / cell), 1.0, 3.0));
    for (int j = -R; j <= R; j++) for (int i = -R; i <= R; i++) {
        vec2 id = n + vec2(i, j), h = hash22(id); float h2 = hash21(id + 4.0);
        float cycle = t_speed + h2, k = pow(max(0.0, sin(fract(cycle) * TAU)), 4.0);
        if (k < 0.01) continue;
        vec2 pos = id + hash22(id + floor(cycle) * 7.0);
        float r = s * (0.4 + h.x) * k; vec2 d = (q - pos) * cell / max(r, 1e-5);
        if (dot(d, d) > 4.0) continue;
        vec3 col = mix(p_color, hsv2rgb(vec3(h.y, 0.6, 1.0)), p_rainbow);
        light += col * k * (sprite(kinds[p_shape], d, 1.4 / max(r * u_res.y, 1.0), h.x, u_time).x + p_glow * exp(-dot(d, d) * 2.0) * 0.5);
    }
    return c + light * energy(uv, 1.0);
}
