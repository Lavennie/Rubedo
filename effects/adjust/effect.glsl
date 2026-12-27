vec3 effect(vec2 uv) {
    vec3 x = pow(sat((tex(uv) - 0.5) * p_contrast + 0.5 + p_brightness), vec3(1.0 / p_gamma));
    return x * vec3(1.0 + 0.3 * p_temperature, 1.0, 1.0 - 0.3 * p_temperature);
}
