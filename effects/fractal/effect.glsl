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
    vec2 z = rel(uv, vec2(p_center_x, p_center_y)) * 2.6 / p_zoom;
    vec2 c = vec2(p_a, p_b) + p_morph * vec2(cos(t_speed * TAU), sin(t_speed * TAU));
    float n = 0.0, m2 = 0.0;
    for (int i = 0; i < 120; i++) { z = vec2(z.x * z.x - z.y * z.y, 2.0 * z.x * z.y) + c; m2 = dot(z, z); if (m2 > 64.0) break; n += 1.0; }
    vec3 light = vec3(0.0);
    if (n < 120.0) {
        float x = (n - log2(max(1.0, log2(m2)))) / 32.0;
        light = mix(p_color1, p_color2, sat(x * 2.0)) * sat(x * 3.0) + vec3(sat(x - 0.6));
        light = mix(light, hsv2rgb(vec3(fract(x * 2.0 + 0.6), 0.8, sat(x * 4.0))), p_rainbow);
    }
    return combine(uv, light, luma(light) * 2.0);
}
