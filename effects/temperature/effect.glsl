vec3 effect(vec2 uv) {
    vec3 c = tex(uv), o = c * (1.0 + vec3(0.28, 0.02, -0.28) * p_temperature + vec3(0.1, -0.18, 0.1) * p_tint);
    return o * (luma(c) + 0.001) / (luma(o) + 0.001);
}
