vec3 effect(vec2 uv) {
    float x = uv.x * p_folds * TAU - t_speed * TAU + uv.y * 2.0, amp = p_amplitude * u_scale / u_res.y * uv.x;
    vec2 q = uv + vec2(0.3 * amp * cos(x), amp * sin(x));
    return src(q) * (1.0 + p_shade * 0.6 * cos(x) * sat(uv.x * 3.0));
}
