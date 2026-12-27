vec3 effect(vec2 uv) {
    vec3 light = vec3(0.0); float t = t_speed * 3.0;
    for (int i = 0; i < 3; i++) {
        float n = float(i);
        float x = uv.x * aspect() * (1.3 + n * 0.5) + n * 7.0;
        float base = p_height + n * 0.07 + (fbm(vec2(x * 0.9, t * 0.3 + n)) - 0.5) * p_waviness;
        float up = base - uv.y;
        float curtain = up > 0.0 ? exp(-up * 6.0) : exp(up * 40.0);
        float rays = pow(noise(vec2(x * 14.0 + sin(x * 2.0 + t) * 2.0, t * 0.8)), 2.0) * 0.8 + 0.25;
        light += mix(p_color1, p_color2, sat(up * 4.0)) * curtain * rays * (0.9 - n * 0.2);
    }
    return screen(tex(uv), light * p_intensity * energy(uv, 1.0));
}
