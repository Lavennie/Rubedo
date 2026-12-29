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
    vec2 k = vec2(aspect(), 1.0), p = uv * k, a = vec2(p_x1, p_y1) * k, b = vec2(p_x2, p_y2) * k;
    vec2 ab = b - a; float len = max(length(ab), 1e-4); vec2 dir = ab / len, n = vec2(-dir.y, dir.x);
    float t = clamp(dot(p - a, dir), 0.0, len), off = sin(t / len * p_waves * TAU - t_speed * TAU) * p_wave * sin(PI * t / len);
    float d = length(p - a - dir * t - n * off) * u_res.y, w = p_width * u_scale * 0.5;
    float on = 1.0 - p_flicker * step(0.82, hash11(floor(u_time * 17.0))) * 0.8;
    float core = sat(w - d + 0.5);
    float g = (exp(-d / (w * 2.5 + 2.0)) * 0.6 + exp(-d / (w * 10.0 + 8.0)) * 0.35) * p_glow;
    vec3 light = (p_color * (core + g) + vec3(1.0) * sat(w * 0.5 - d + 0.5) * 0.85) * on;
    return combine(uv, light, core * on);
}
