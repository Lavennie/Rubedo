vec3 effect(vec2 uv) {
    vec3 c = tex(uv) * pow(2.0, p_exposure); float l = luma(c);
    float s = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
    return mix(vec3(l), c, p_saturation * (1.0 + p_vibrance * (1.0 - sat(s))));
}
