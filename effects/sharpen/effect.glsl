vec3 effect(vec2 uv) {
    float r = max(0.5, p_radius * u_scale);
    if (u_pass == 0) return blur_line(uv, vec2(1, 0), r);
    if (u_pass == 1) return blur_line(uv, vec2(0, 1), r);
    vec3 c = orig(uv); return c + (c - tex(uv)) * p_amount;
}
