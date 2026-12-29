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
    float s = max(8.0, p_size * u_scale); vec2 q = uv * u_res / s, id = floor(q), f = fract(q);
    float flip = step(0.5, hash21(id + floor(u_time * p_change) * 7.0)); if (flip > 0.5) f.x = 1.0 - f.x;
    vec2 c = f.x + f.y < 1.0 ? f : 1.0 - f;
    float d = abs(length(c) - 0.5) * s, w = p_width * u_scale * 0.5;
    float line = sat(w - d + 0.5), halo = exp(-d / (w + 3.0)) * 0.35 * p_glow;
    float dir = mod(id.x + id.y, 2.0) * 2.0 - 1.0; if (flip > 0.5) dir = -dir;
    float along = atan(c.y, c.x) / (PI * 0.5);
    float flow_ = 0.5 + 0.5 * sin((along * dir - t_speed * 2.0) * TAU);
    vec3 col = mix(p_color, p_color2, pow(flow_, 4.0));
    return combine(uv, col * (line + halo), line);
}
