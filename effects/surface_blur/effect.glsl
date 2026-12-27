vec3 effect(vec2 uv) {
    vec3 c = tex(uv), sum = c; float total = 1.0;
    for (int i = 0; i < 48; i++) {
        float k = sqrt((float(i) + 0.5) / 48.0), t = float(i) * 2.39996323;
        vec3 s = src(uv + vec2(cos(t), sin(t)) * k * p_radius * u_scale / u_res);
        vec3 d = s - c; float w = exp(-dot(d, d) / (p_threshold * p_threshold));
        sum += s * w; total += w;
    }
    return sum / total;
}
