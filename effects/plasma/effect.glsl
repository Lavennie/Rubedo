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
    vec2 p = uv * vec2(aspect(), 1.0) * 6.0 / p_scale; float t = t_speed * TAU;
    float v = sin(p.x + t) + sin(p.y * 1.3 - t * 0.7) + sin((p.x + p.y) * 0.7 + t * 1.3) + sin(length(p - vec2(3.0 + 2.0 * sin(t * 0.4), 3.0)) * 1.6 - t);
    float x = sat(v / 8.0 * p_contrast + 0.5);
    vec3 col = x < 0.5 ? mix(p_color1, p_color2, x * 2.0) : mix(p_color2, p_color3, x * 2.0 - 1.0);
    col = mix(col, hsv2rgb(vec3(fract(x * 1.5 + t_speed * 0.2), 0.8, 1.0)), p_rainbow);
    col = mix(col, col * pow(abs(sin(v * 6.0)), 0.3), p_lines);
    return combine(uv, col, 1.0);
}
