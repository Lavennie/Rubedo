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
    float s = max(8.0, p_size * u_scale); vec2 p = uv * u_res / s;
    vec3 v = voronoi(p, t_speed * TAU);
    float e = (v.y - v.x) * s * 0.5, w = p_width * u_scale * 0.5;
    float line = sat(w - e + 0.5), halo = exp(-e / (w * 3.0 + 2.0)) * 0.4 * p_glow;
    vec3 light = p_color * (line + halo) + p_color2 * p_fill * sat(1.0 - v.x) * (0.5 + 0.5 * v.z);
    float cover = line;
    if (p_style == 1) {
        float dot_ = sat((w + 2.0 * u_scale) - v.x * s + 0.5);
        light = p_color * (dot_ + exp(-v.x * s / (w * 4.0 + 3.0)) * 0.5 * p_glow) + p_color2 * sat(w * 0.5 - e + 0.5) * 0.7; cover = dot_;
    } else if (p_style == 2) light = mix(p_color2, p_color, v.z) * (p_fill + pow(v.x, 3.0) * 0.6) + vec3(1.0) * line * 0.7 + p_color * halo;
    return combine(uv, light, cover);
}
