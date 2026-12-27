vec3 effect(vec2 uv) {
    float e = u_has_field == 1 ? energy(uv, 0.0) : 1.0 - smoothstep(p_radius * 0.6, p_radius, length(rel(uv, vec2(p_center_x, p_center_y))));
    vec2 p = uv * vec2(aspect(), 1.0) * 7.0 / p_scale + flow(uv) * t_speed * 3.0; float t = t_speed * 4.0;
    float v = 0.0;
    for (int i = 0; i < 3; i++) {
        float n = fbm3(vec3(p * (1.0 + float(i) * 0.7) + float(i) * 5.0, t * (0.6 + 0.2 * float(i))));
        v += 0.018 / (abs(n - 0.5) + 0.012);
    }
    vec2 o = (vec2(noise(p * 3.0 + t), noise(p * 3.0 - t + 7.0)) - 0.5) * p_warp_px * u_scale * e / u_res;
    vec3 c = src(uv + o) + p_color * e * 0.25 * p_intensity;
    return screen(c, mix(p_color, p_core, sat(v - 1.2)) * sat(v * 0.6 - 0.15) * e * p_intensity);
}
