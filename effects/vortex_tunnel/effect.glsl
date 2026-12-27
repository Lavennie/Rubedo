vec3 effect(vec2 uv) {
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)); float r = max(length(d), 0.001), a = atan(d.y, d.x) / TAU;
    vec2 q = vec2(a * 2.0 + p_twist * r, p_depth / r + t_speed);
    return src(q) * (1.0 - p_fade * (1.0 - smoothstep(0.0, 0.35, r)));
}
