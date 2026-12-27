vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = uv - c;
    d = vec2(d.x + d.y * p_skew_x, d.y + d.x * p_skew_y) / vec2(p_stretch_x, p_stretch_y);
    return src(c + d);
}
