vec4 transition(vec2 uv, float t) {
    float s = t * t * (3.0 - 2.0 * t);
    return mix(from((uv - 0.5) / (1.0 + s) + 0.5), to((uv - 0.5) / (0.5 + 0.5 * s) + 0.5), s);
}
