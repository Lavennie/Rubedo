vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = (c - uv) * p_length / 64.0;
    vec2 q = uv + d * hash21(uv * u_res); float sum = 0.0, w = 1.0;
    for (int i = 0; i < 64; i++) { sum += max(0.0, luma(src(q)) - p_threshold) * w; q += d; w *= 0.97; }
    vec2 r = rel(uv, c);
    float beams = 0.6 + 0.8 * noise(vec2(atan(r.y, r.x) * 9.0, t_flicker));
    return screen(tex(uv), p_color * sat(sum / 16.0 * p_intensity * beams));
}
