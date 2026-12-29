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
    vec2 p = rel(uv, vec2(p_center_x, p_center_y)); vec3 light = vec3(0.0);
    float haze = mix(1.0, fbm3(vec3(uv * vec2(aspect(), 1.0) * 5.0 + vec2(0.0, -u_time * 0.3), u_time * 0.2)) * 2.0, p_haze);
    for (int i = 0; i < p_count; i++) {
        float n = float(i), k = p_count == 1 ? 0.5 : n / float(p_count - 1);
        float a = radians(p_angle + (k - 0.5) * p_spread) + sin(t_speed * TAU + n * 2.4) * 0.3 * step(0.0001, t_speed);
        vec2 dir = vec2(cos(a), sin(a));
        float along = dot(p, dir); if (along <= 0.0) continue;
        float d = abs(dot(p, vec2(-dir.y, dir.x))) * u_res.y, w = p_width * u_scale * 0.5;
        vec3 col = mix(mod(n, 2.0) == 0.0 ? p_color : p_color2, hsv2rgb(vec3(fract(k + u_time * 0.1), 0.9, 1.0)), p_rainbow);
        light += (col * (exp(-d / (w * 4.0 + 2.0)) * 0.45 * p_glow + sat(w - d + 0.5)) + sat(w * 0.35 - d + 0.5) * 0.7) * haze;
    }
    light += p_color * exp(-length(p) * 30.0) * p_glow;
    return combine(uv, light, luma(light));
}
