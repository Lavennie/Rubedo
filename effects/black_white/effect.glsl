vec3 effect(vec2 uv) {
    float l = dot(tex(uv), vec3(p_red, p_green, p_blue)) / max(0.01, p_red + p_green + p_blue);
    return sat((l - 0.5) * p_contrast + 0.5) * p_tint;
}
