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
    float a = radians(p_angle); vec2 dir = vec2(cos(a), sin(a)), p = uv * vec2(aspect(), 1.0); vec3 light = vec3(0.0);
    for (int i = 0; i < p_count; i++) {
        float tt = t_speed + hash11(float(i) + 0.3), k = fract(tt), id = floor(tt) * 61.0 + float(i);
        vec2 h = hash22(vec2(id, 4.0));
        vec2 head = vec2(h.x * aspect(), h.y) + dir * (k - 0.5) * 1.6;
        vec2 q = p - head; float along = clamp(dot(q, dir), -p_length, 0.0);
        float d = length(q - dir * along) * u_res.y, fade = 1.0 + along / p_length;
        light += p_color * exp(-d / max(0.5, p_width * u_scale * (0.3 + 0.7 * fade))) * fade * fade * sin(PI * k);
        light += exp(-length(q) * u_res.y / (p_width * u_scale * 2.0 + 0.5)) * sin(PI * k);
    }
    return combine(uv, light, luma(light));
}
