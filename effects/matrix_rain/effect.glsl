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
    float s = max(5.0, p_size * u_scale); vec2 q = uv * u_res / s, id = floor(q), f = fract(q);
    float h = hash21(vec2(id.x, 3.0)), rows = u_res.y / s;
    float period = rows + p_length + h * rows;
    float head = mod(t_speed * rows * (0.5 + h) + h * 91.0, period);
    float behind = head - id.y; if (behind < 0.0) behind += period;
    float trail = sat(1.0 - behind / p_length) * step(hash21(vec2(id.x, 8.0)), p_density);
    float ch = floor(u_time * 8.0 * hash21(id + 1.0) + hash21(id) * 40.0);
    vec2 g = floor(f * vec2(5.0, 7.0));
    float on = 0.0;
    if (g.x >= 1.0 && g.x < 4.0 && g.y >= 1.0 && g.y < 6.0) on = step(0.5, hash31(vec3(g, ch + id.x * 7.0 + id.y * 13.0)));
    vec3 col = mix(p_color, vec3(0.9, 1.0, 0.92), step(behind, 1.0));
    vec3 light = col * on * trail + p_color * trail * trail * exp(-dot(f - 0.5, f - 0.5) * 6.0) * 0.3 * p_glow;
    return combine(uv, light, on * trail);
}
