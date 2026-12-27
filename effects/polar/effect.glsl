vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c);
    float r = length(d) * 1.6 / p_zoom, a = fract((atan(d.y, d.x) + radians(p_rotate)) / TAU);
    vec2 q = vec2(abs(a * 2.0 - 1.0), p_inside == 1 ? r : 1.0 - r);
    return src(mix(uv, q, p_amount));
}
