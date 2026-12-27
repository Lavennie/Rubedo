vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = (uv - c) * 2.0;
    float r2 = dot(d * vec2(1.25, 0.95), d * vec2(1.25, 0.95));
    vec2 m = d * (0.6 + r2 * p_amount); if (p_side == 1) m = -m;
    vec3 col = src(c + m * 0.5);
    col = mix(col, vec3(luma(col)) * p_tint * 1.15, p_tint_amount);
    float shade = 1.0 - 0.6 * smoothstep(0.5, 1.6, r2);
    float hl = exp(-pow(length((d - vec2(-0.35, -0.55)) * vec2(1.0, 2.2)) * 2.5, 2.0));
    return col * shade + hl * 0.6 + p_tint * exp(-abs(r2 - 0.92) * 14.0) * 0.25;
}
