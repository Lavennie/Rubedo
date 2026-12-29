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
    float s = max(8.0, p_size * u_scale); vec2 q = uv * u_res / s, id = floor(q), f = fract(q) - 0.5;
    float h = hash21(id), d = 1e6, node = 1e6, along = 0.0;
    if (hash21(id + 7.0) < p_density) {
        if (h < 0.3) { d = abs(f.y); along = f.x + id.x; }
        else if (h < 0.55) { d = abs(f.x); along = f.y + id.y; }
        else if (h < 0.8) { d = abs((f.x + f.y * (h < 0.67 ? 1.0 : -1.0)) * 0.707); along = f.x + id.x + id.y; }
        else { d = max(abs(f.y), -f.x); node = length(f); along = f.x + id.x; }
    }
    float w = p_width * u_scale * 0.5;
    float line = sat(w - d * s + 0.5), pad = sat(w * 2.6 - abs(node * s - w * 3.0) + 0.5) * step(h, 2.0) * step(node, 1.0);
    float pulse = pow(sat(1.0 - fract(along * 0.13 - t_speed * 0.7 + hash11(id.y) ) * 4.0), 2.0);
    vec3 light = mix(p_color, p_color2, pulse) * (line + pad) + p_color2 * exp(-d * s / (w * 3.0 + 2.0)) * pulse * p_glow * 0.6;
    return combine(uv, light, max(line, pad));
}
