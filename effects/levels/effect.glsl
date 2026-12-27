vec3 effect(vec2 uv) {
    vec3 c = sat((tex(uv) - p_black) / max(0.001, p_white - p_black));
    return mix(vec3(p_out_black), vec3(p_out_white), pow(c, vec3(1.0 / p_gamma)));
}
