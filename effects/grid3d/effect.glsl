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
    float below = uv.y - p_horizon; if (p_ceiling == 1) below = abs(below);
    vec3 light = vec3(0.0);
    if (below > 0.001) {
        float z = 0.25 / below; vec2 g = vec2((uv.x - 0.5) * aspect() * z, z + t_speed);
        if (p_hills > 0.0) g.y += sin(g.x * 2.0) * p_hills * 0.3;
        vec2 f = abs(fract(g / p_spacing) - 0.5);
        vec2 per_px = vec2(z / u_res.y, z * z * 4.0 / u_res.y) / p_spacing;
        vec2 d = (0.5 - f) / max(per_px, vec2(1e-5));
        float w = p_width * u_scale * 0.5;
        float line = max(sat(w - d.x + 0.5), sat(w - d.y + 0.5));
        float halo = (exp(-d.x / (w * 5.0 + 1.0)) + exp(-d.y / (w * 5.0 + 1.0))) * 0.25 * p_glow;
        light = p_color * (line + halo) * smoothstep(0.0, 0.12, below);
    }
    light += p_color * exp(-abs(uv.y - p_horizon) * 70.0) * p_glow * 0.6;
    return combine(uv, light, luma(light) * 2.0);
}
