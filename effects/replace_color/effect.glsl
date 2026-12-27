vec3 effect(vec2 uv) {
    vec3 c = tex(uv), h = rgb2hsv(c), a = rgb2hsv(p_from), b = rgb2hsv(p_to);
    float d = abs(fract(h.x - a.x + 0.5) - 0.5);
    float w = (1.0 - smoothstep(p_range, p_range + p_softness, d)) * smoothstep(0.06, 0.2, h.y);
    vec3 n = hsv2rgb(vec3(fract(h.x + b.x - a.x), sat(h.y * b.y / max(a.y, 0.05)), sat(h.z * b.z / max(a.z, 0.05))));
    return mix(c, n, w);
}
