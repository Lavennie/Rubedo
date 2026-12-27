vec3 effect(vec2 uv) {
    vec3 c = tex(uv); float l = luma(c);
    vec3 s = l < 0.5 ? p_tint * l * 2.0 : mix(p_tint, vec3(1.0, 0.98, 0.94), l * 2.0 - 1.0);
    s = mix(vec3(0.12, 0.09, 0.07), vec3(1.0), 0.0) * p_fade * (1.0 - l) + s;
    return mix(c, s, p_amount);
}
