// a gust of petals crosses the screen and carries the old picture off
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y, cell = asp / float(p_petals);
    vec2 p = uv * vec2(asp, 1.0);
    float front = mix(-0.55, 1.55, t);
    float m = smoothstep(0.03, -0.03, uv.x - front + (fbm(uv * vec2(3.0, 6.0)) - 0.5) * 0.25);
    if (t <= 0.001) m = 0.0;
    if (t >= 0.999) m = 1.0;
    vec4 col = mix(from(uv), to(uv), m);
    float travel = t * asp * 1.9;
    vec2 moving = p - vec2(travel, sin(p.x * 3.0 - t * 7.0) * 0.06);
    for (int layer = 0; layer < 3; layer++) {
        float fl = float(layer);
        vec2 g = (moving + fl * vec2(0.37, 0.61) * cell) / cell, base = floor(g);
        for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
            vec2 id = base + vec2(i, j), h = hash22(id + fl * 17.0);
            vec2 c = id + 0.2 + 0.6 * h;
            float at = (c.x * cell + travel) / asp;                 // where it is on screen
            float band = 1.0 - smoothstep(0.18, 0.5, abs(at - front + (h.y - 0.5) * 0.3));
            if (band <= 0.0) continue;
            vec2 d = rot(h.x * 6.28 + t * (6.0 + 9.0 * h.y)) * (g - c);
            d.y *= 1.5 + sin(t * 20.0 + h.x * 30.0) * 0.6;
            float size = (0.55 + 0.4 * h.y) * band;
            float q = length(vec2(d.x, abs(d.y) + d.x * d.x * 0.8)) / max(size, 1e-4);
            float a = smoothstep(1.0, 0.85, q) * sat(t * 20.0) * sat((1.0 - t) * 20.0);
            if (a <= 0.0) continue;
            vec3 tone = p_petal * (0.6 + 0.55 * h.y + 0.25 * (d.x / max(size, 1e-4)));
            col = layer_over(vec4(tone, 1.0) * a, col);
        }
    }
    return col;
}
