vec3 effect(vec2 uv) {
    float r = p_radius * u_scale;
    if (u_pass == 0) return blur_line(uv, vec2(1, 0), r);
    if (u_pass == 1) return blur_line(uv, vec2(0, 1), r);
    vec3 c = orig(uv), b = tex(uv) * vec3(1.0 + 0.15 * p_warmth, 1.0, 1.0 - 0.15 * p_warmth);
    return mix(c, screen(c, b * b), p_amount);
}
