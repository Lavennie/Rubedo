vec3 effect(vec2 uv) {
    vec3 c = tex(uv); float l = luma(c);
    float ws = 1.0 - smoothstep(0.0, 0.55, l), wh = smoothstep(0.45, 1.0, l), wm = sat(1.0 - ws - wh);
    c += 0.5 * (ws * p_shadows * (1.0 - l) + wm * p_mids * 0.5 + wh * p_highlights * 0.6);
    c += ws * (p_shadow_tint - 0.502) * 0.8 + wm * (p_mid_tint - 0.502) * 0.6 + wh * (p_high_tint - 0.502) * 0.5;
    return c;
}
