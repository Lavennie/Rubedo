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
    vec2 d = rot(radians(-p_angle)) * rel(uv, vec2(p_center_x, p_center_y)) / p_size;
    d.y /= max(0.1, 1.0 - p_tilt);
    float r = length(d), a = atan(d.y, d.x) - t_spin * TAU;
    float arm = 0.5 + 0.5 * cos(float(p_arms) * (a - p_twist * log(r + 0.12)));
    vec2 sp = rot(-t_spin * TAU - p_twist * log(r + 0.12)) * d;
    float n = fbm(sp * 7.0 + 3.0), n2 = fbm(sp * 17.0);
    float body = (pow(arm, 2.5) * (0.45 + 1.1 * n) + 0.12 * n) * exp(-r * 2.4);
    body *= 1.0 - 0.6 * smoothstep(0.55, 0.75, n2) * sat(r * 3.0);
    vec3 light = mix(p_color, p_dust, sat(r * 1.3)) * body * 2.2;
    light += p_core * (exp(-r * r * 60.0) * 1.3 + exp(-r * 6.0) * 0.55);
    for (int l = 0; l < 2; l++) {
        float scale = l == 0 ? 55.0 : 120.0; vec2 q = sp * scale, id = floor(q); vec2 h = hash22(id + float(l) * 7.0);
        float star = exp(-dot(fract(q) - 0.2 - 0.6 * h, fract(q) - 0.2 - 0.6 * h) * 40.0) * step(0.86, hash21(id + 2.0));
        light += mix(vec3(1.0), p_color, h.x * 0.5) * star * p_stars * sat(body * 3.0 + exp(-r * 3.0) * 0.4) * (0.7 + 0.3 * sin(u_time * 3.0 + h.y * 20.0));
    }
    return combine(uv, light, luma(light) * 1.4);
}
