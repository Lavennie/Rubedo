vec3 effect(vec2 uv) {
    vec3 c = tex(uv);
    vec3 x = vec3(c.r * c.r * (3.0 - 2.0 * c.r), mix(c.g, c.g * c.g * (3.0 - 2.0 * c.g), 0.6) * 1.04, c.b * 0.7 + 0.14);
    return mix(c, x, p_amount);
}
