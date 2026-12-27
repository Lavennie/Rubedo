int glyph(int level) {
    int g[10] = int[](0, 4096, 65600, 332772, 15255086, 23385164, 15252014, 13199452, 15324974, 11512810);
    return g[level];
}
vec3 effect(vec2 uv) {
    float s = max(5.0, float(p_size) * u_scale); vec2 cell = floor(uv * u_res / s), f = fract(uv * u_res / s);
    vec3 c = src((cell + 0.5) * s / u_res);
    int level = int(clamp(luma(c) * 10.0, 0.0, 9.0));
    ivec2 i = ivec2(floor(f * vec2(6.0, 6.0))) - ivec2(0, 0);
    float on = 0.0;
    if (i.x < 5 && i.y < 5) on = float((glyph(level) >> (i.x + 5 * i.y)) & 1);
    vec3 ink = p_mode == 0 ? c / max(0.35, max(c.r, max(c.g, c.b))) : p_mode == 1 ? vec3(0.25, 1.0, 0.35) : p_color;
    return mix(tex(uv) * p_background, ink, on);
}
