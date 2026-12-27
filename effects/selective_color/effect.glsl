vec3 effect(vec2 uv) {
    vec3 c = tex(uv), h = rgb2hsv(c), k = rgb2hsv(p_keep);
    float d = abs(fract(h.x - k.x + 0.5) - 0.5);
    float w = (1.0 - smoothstep(p_range, p_range + p_softness, d)) * smoothstep(0.08, 0.25, h.y);
    return mix(c, vec3(luma(c)), (1.0 - w) * p_amount);
}
