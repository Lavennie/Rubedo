vec3 effect(vec2 uv) {
    vec3 sum = vec3(0.0); float len = p_length * u_scale;
    for (int r = 0; r < p_rays; r++) {
        float a = radians(p_angle) + PI * float(r) / float(p_rays) * (p_rays == 1 ? 0.0 : 1.0);
        vec2 d = vec2(cos(a), sin(a)) / u_res;
        for (int i = -16; i <= 16; i++) {
            if (i == 0) continue;
            float x = float(i) / 16.0;
            vec3 s = src(uv + d * x * len);
            sum += sat((s - p_threshold) * 4.0) * (1.0 - abs(x)) * (1.0 - abs(x));
        }
    }
    return tex(uv) + sum / 10.0 * p_intensity;
}
