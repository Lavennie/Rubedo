vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c) / p_size;
    float r = length(d), a = atan(d.y, d.x);
    vec3 f = p_color * (exp(-r * 18.0) * 2.0 + exp(-r * 4.0) * 0.5);
    f += p_color * pow(abs(cos(a * 4.0 + t_shimmer)), 40.0) * exp(-r * 5.0);
    f += p_color * exp(-abs(d.y) * 90.0) * exp(-abs(d.x) * 2.0) * 0.8;
    vec2 axis = vec2(0.5) - c;
    for (int i = 1; i <= 6; i++) {
        float n = float(i), k = n * 0.38 - 0.1, rad = 0.02 + 0.06 * hash11(n * 7.0);
        float q = length(rel(uv, c + axis * k * 1.6)) / p_size;
        vec3 tint = hsv2rgb(vec3(fract(n * 0.17), 0.5, 1.0));
        f += tint * (1.0 - smoothstep(rad * 0.85, rad, q)) * (0.06 + 0.1 * smoothstep(rad * 0.4, rad, q));
    }
    return screen(tex(uv), f * p_intensity);
}
