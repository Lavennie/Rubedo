vec4 transition(vec2 uv, float t) {
    float l = luma(from(uv).rgb);
    float m = sat((t * (1.0 + p_softness) - l) / p_softness);
    if (t >= 0.999) m = 1.0;
    return mix(from(uv), to(uv), m);
}
