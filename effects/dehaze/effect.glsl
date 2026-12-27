vec3 effect(vec2 uv) {
    vec3 c = tex(uv), b = blur_disc(uv, 20.0 * u_scale);
    float veil = min(b.r, min(b.g, b.b)) * p_amount * 0.8;
    vec3 o = (c - veil) / (1.0 - veil);
    return mix(vec3(luma(o)), o, 1.0 + p_amount * 0.3);
}
