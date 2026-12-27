vec3 effect(vec2 uv) {
    float t = t_speed * TAU; vec3 leak = vec3(0.0), k[3] = vec3[](p_color1, p_color2, p_color3);
    for (int i = 0; i < 3; i++) {
        float n = float(i);
        vec2 c = 0.5 + vec2(0.55 * sin(t * (0.5 + 0.2 * n) + 2.1 * n), 0.5 * cos(t * (0.4 + 0.15 * n) + 4.0 * n));
        leak += exp(-dot(uv - c, uv - c) / 0.08) * k[i];
    }
    return screen(tex(uv), leak * p_intensity);
}
