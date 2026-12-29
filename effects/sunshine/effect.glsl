vec3 effect(vec2 uv) {
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)); float r = length(d), a = atan(d.y, d.x) / TAU + t_speed;
    float ray = anoise(a * TAU, float(p_count) * 3.0 / TAU, 0.5) * 0.6 + pow(0.5 + 0.5 * cos(a * TAU * float(p_count)), 4.0) * 0.5;
    vec3 light = p_color * (exp(-r * 7.0) * 1.3 + ray * exp(-r * 1.4) * 0.45 * p_rays);
    vec3 c = tex(uv) * mix(vec3(1.0), vec3(1.08, 1.02, 0.9), p_warmth);
    return screen(c, light);
}
