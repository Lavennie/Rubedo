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
    vec2 p = uv * vec2(aspect(), 1.0) * 2.5 / p_scale; float t = t_speed * 2.0;
    vec2 w = vec2(fbm3(vec3(p, t * 0.3)), fbm3(vec3(p + 5.2, t * 0.3)));
    float n = fbm3(vec3(p + w * 2.0, t * 0.2)), m = fbm3(vec3(p * 1.7 - w * 1.5 + 9.0, t * 0.25));
    vec3 light = p_color1 * smoothstep(0.3, 0.8, n) + p_color2 * pow(smoothstep(0.4, 0.85, m), 1.5) + p_color3 * pow(sat(1.0 - abs(n - m) * 7.0), 3.0) * smoothstep(0.4, 0.7, n) * 0.6;
    light *= p_density;
    vec2 q = uv * u_res / max(2.0, 5.0 * u_scale); vec2 id = floor(q), h = hash22(id);
    light += step(0.985, hash21(id + 8.0)) * exp(-dot(fract(q) - h, fract(q) - h) * 9.0) * p_stars * (0.6 + 0.4 * sin(u_time * 3.0 + h.x * 30.0));
    return combine(uv, light, luma(light) * 1.5);
}
