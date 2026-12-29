vec3 effect(vec2 uv) {
    float r = p_radius * u_scale; if (r < 0.5) return tex(uv);
    vec3 sum = vec3(0.0); float total = 0.0;
    for (int i = 0; i < 120; i++) {
        float k = sqrt((float(i) + 0.5) / 120.0), t = float(i) * 2.39996323;
        vec2 o = vec2(cos(t), sin(t)) * k;
        if (p_shape > 0) {
            int more[9] = int[](34, 35, 30, 36, 43, 41, 42, 46, 44);
            int kind = p_shape >= 4 ? more[p_shape - 4] : p_shape == 1 ? 14 : p_shape == 2 ? 3 : 2;
            if (sprite(kind, o * 1.05, 0.2, 0.0, 0.0).x < 0.5) continue;
        }
        vec3 c = src(uv - o * r / u_res);
        vec3 w = 1.0 + p_highlights * pow(c, vec3(6.0)) * 4.0;
        sum += c * w; total += luma(w);
    }
    return sum / max(total, 0.001);
}
