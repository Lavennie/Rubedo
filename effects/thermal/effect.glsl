vec3 effect(vec2 uv) {
    vec3 c = tex(uv); float l = sat((luma(c) - 0.5) * p_contrast + 0.5);
    vec3 g[5] = vec3[](vec3(0.02,0.0,0.25), vec3(0.45,0.0,0.65), vec3(0.95,0.15,0.2), vec3(1.0,0.7,0.0), vec3(1.0,1.0,0.85));
    float x = l * 4.0; int i = int(min(floor(x), 3.0));
    return mix(c, mix(g[i], g[i + 1], x - float(i)), p_amount);
}
