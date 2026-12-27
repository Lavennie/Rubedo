vec3 effect(vec2 uv) {
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)); float r = length(d), a = atan(d.y, d.x) / TAU;
    float cells = 260.0, id = floor(a * cells), f = fract(a * cells), t = floor(t_speed);
    float on = step(1.0 - p_density * 0.6, hash21(vec2(id, t)));
    float start = p_radius * (0.9 + 0.8 * hash21(vec2(t, id)));
    float w = sat((r - start) * 2.5) * (1.0 - abs(f * 2.0 - 1.0));
    return mix(tex(uv), p_color, sat(on * w * 2.0) * p_opacity);
}
