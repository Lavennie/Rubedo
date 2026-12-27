float bayer(vec2 p) {
    int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
    ivec2 i = ivec2(mod(p, 4.0)); return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0 - 0.5;
}
vec3 effect(vec2 uv) {
    float s = max(1.0, float(p_size) * u_scale);
    vec2 cell = floor(uv * u_res / s);
    vec3 c = src((cell + 0.5) * s / u_res);
    float d = bayer(cell) * p_dither;
    if (p_palette == 0) { float n = float(p_levels - 1); return floor(c * n + 0.5 + d) / n; }
    if (p_palette == 1 || p_palette == 4 || p_palette == 5) {
        float l = sat(floor(luma(c) * 3.0 + 0.5 + d) / 3.0);
        vec3 a = p_palette == 1 ? vec3(0.06, 0.22, 0.06) : p_palette == 4 ? vec3(0.1, 0.05, 0.22) : vec3(0.08, 0.03, 0.0);
        vec3 b = p_palette == 1 ? vec3(0.61, 0.74, 0.06) : p_palette == 4 ? vec3(0.72, 1.0, 0.35) : vec3(1.0, 0.72, 0.1);
        return mix(a, b, l);
    }
    vec3 pico[16] = vec3[](vec3(0,0,0), vec3(29,43,83), vec3(126,37,83), vec3(0,135,81), vec3(171,82,54), vec3(95,87,79), vec3(194,195,199), vec3(255,241,232), vec3(255,0,77), vec3(255,163,0), vec3(255,236,39), vec3(0,228,54), vec3(41,173,255), vec3(131,118,156), vec3(255,119,168), vec3(255,204,170));
    vec3 cga[4] = vec3[](vec3(0,0,0), vec3(85,255,255), vec3(255,85,255), vec3(255,255,255));
    vec3 t = c + d * 0.25, best = vec3(0.0); float dist = 10.0;
    for (int i = 0; i < (p_palette == 2 ? 4 : 16); i++) {
        vec3 k = (p_palette == 2 ? cga[i] : pico[i]) / 255.0; vec3 e = (k - t) * vec3(0.8, 1.0, 0.7); float q = dot(e, e);
        if (q < dist) { dist = q; best = k; }
    }
    return best;
}
