vec3 effect(vec2 uv) {
    vec3 c = tex(uv); float w = smoothstep(0.2, 0.8, luma(c) + p_balance);
    vec3 t = mix(p_shadow, p_highlight, w);
    return mix(c, overlay(c, t), p_amount);
}
