vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y);
    return src(c + (uv - c) / (1.0 + p_amount * (0.5 - 0.5 * cos(TAU * t_speed))));
}
