vec3 effect(vec2 uv) {
    float r = length((uv - vec2(p_center_x, p_center_y)) * 2.0);
    return mix(tex(uv), p_color, p_amount * sat((r - p_size) / 0.6));
}
