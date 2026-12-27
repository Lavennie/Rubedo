vec3 effect(vec2 uv) {
    float r = p_radius * u_scale;
    if (u_pass == 0) return sat((tex(uv) - p_threshold) * 2.0);
    if (u_pass == 1) return blur_line(uv, vec2(1, 0), r);
    return orig(uv) + blur_line(uv, vec2(0, 1), r) * p_intensity * p_tint;
}
