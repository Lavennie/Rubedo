vec3 combine(vec2 uv, vec3 light, float cover) {
    vec3 c = tex(uv) * (1.0 - p_darken);
    light *= p_opacity; cover = sat(cover) * p_opacity;
    if (p_blend == 4) return c * sat(vec3(1.0 - cover) + light);                                   // tint
    if (p_blend == 5) return mix(c, overlay(c, sat(light / max(cover, 0.05))), cover);
    if (p_blend == 6) return abs(c - sat(light));
    if (p_blend == 7) return c + light * smoothstep(0.3, 0.75, luma(tex(uv)));
    if (p_blend == 0) return screen(c, light);
    if (p_blend == 1) return c + light;
    if (p_blend == 2) return c * (1.0 - cover) + light;
    return c + light * (1.0 - smoothstep(0.15, 0.6, luma(tex(uv))));
}

vec3 effect(vec2 uv) {
    vec3 light = vec3(0.0); float cover = 0.0;
    float cols = float(p_across), t = t_speed * TAU;
    for (int j = 0; j < 22; j++) {
        float dz = float(j) / 21.0, persp = 0.45 + dz * 0.9;
        float x = (uv.x - 0.5) / persp * cols * 0.7, i = floor(x + 0.5);
        for (int k = -1; k <= 1; k++) {
            float ii = i + float(k), wx = ii / cols;
            float wave = sin(wx * TAU * p_waves * 1.5 + t + dz * 4.0) * cos(dz * 6.0 - t * 0.7 + wx * 9.0);
            vec2 pos = vec2(0.5 + ii / (cols * 0.7) * persp, p_horizon + (dz - 0.5) * 0.45 - wave * p_height * persp);
            float d = length(rel(uv, pos)) * u_res.y, r = p_size * persp * u_res.x / cols * 0.6;
            float a = sat(r - d + 0.5) * (0.3 + 0.7 * dz);
            vec3 col = mix(p_color, p_color2, sat(wave));
            light = light * (1.0 - a) + col * a; cover = max(cover, a);
        }
    }
    return combine(uv, light, cover);
}
