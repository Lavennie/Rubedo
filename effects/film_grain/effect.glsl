vec3 effect(vec2 uv) {
    float s = max(1.0, p_size * u_scale), f = floor(u_time * 30.0);
    vec2 cell = floor(uv * u_res / s) + vec2(f * 17.0, f * 31.0);
    float n = hash21(cell) + hash21(cell + 71.0) - 1.0;
    vec3 cn = vec3(n, hash21(cell + 13.0) + hash21(cell + 37.0) - 1.0, hash21(cell + 53.0) + hash21(cell + 97.0) - 1.0);
    return tex(uv) + mix(vec3(n), cn, p_color_noise) * p_amount * 0.55;
}
