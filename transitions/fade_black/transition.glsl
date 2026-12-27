vec4 transition(vec2 uv, float t) {
    vec4 c = vec4(p_tint, 1.0);
    return t < 0.5 ? mix(from(uv), c, t * 2.0) : mix(c, to(uv), t * 2.0 - 1.0);
}
