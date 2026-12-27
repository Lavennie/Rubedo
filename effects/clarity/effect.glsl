vec3 effect(vec2 uv) {
    vec3 c = tex(uv); float l = luma(c), m = 4.0 * l * (1.0 - l);
    return c + (l - luma(blur_disc(uv, p_radius * u_scale))) * p_amount * (0.4 + 0.6 * m);
}
