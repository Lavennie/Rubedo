vec3 effect(vec2 uv) {
    vec3 c = tex(uv); float l = luma(c);
    vec3 t = mix(p_cool, p_warm, smoothstep(0.15, 0.85, l));
    vec3 g = t * l / max(0.05, luma(t));
    return mix(c, mix(c, g, 0.7) * 1.02, p_amount);
}
