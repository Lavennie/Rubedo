vec4 transition(vec2 uv, float t) {
    float f = pow(1.0 - abs(t * 2.0 - 1.0), 2.0);
    vec4 c = t < 0.5 ? from(uv) : to(uv);
    return mix(c, vec4(p_tint, 1.0), f);
}
