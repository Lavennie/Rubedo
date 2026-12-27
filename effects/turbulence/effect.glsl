vec3 effect(vec2 uv) {
    vec2 q = uv * u_res / (p_size * u_scale);
    vec2 d = vec2(fbm3(vec3(q, t_speed)), fbm3(vec3(q + 31.0, t_speed))) - 0.5;
    return src(uv + d * 2.0 * p_amount * u_scale * energy(uv, 1.0) / u_res);
}
