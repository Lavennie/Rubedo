vec3 effect(vec2 uv) {
    float t = floor(t_speed * 2.0);
    vec2 o = (hash22(vec2(t, 1.0)) - 0.5) * 2.0 * p_amount * u_scale / u_res;
    vec2 prev = (hash22(vec2(t - 1.0, 1.0)) - 0.5) * 2.0 * p_amount * u_scale / u_res;
    vec3 sum = vec3(0.0);
    for (int i = 0; i < 8; i++) sum += src((uv - 0.5) / 1.08 + 0.5 + mix(o, prev, float(i) / 8.0 * p_blur));
    return sum / 8.0;
}
