vec3 effect(vec2 uv) {
    vec2 q = uv * u_res / max(1.0, p_size * u_scale);
    vec2 o = vec2(noise(q), noise(q + 37.2)) - 0.5;
    vec3 c = src(uv + o * 2.0 * p_amount * u_scale / u_res);
    return mix(c, p_tint, p_tint_amount);
}
