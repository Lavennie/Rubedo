vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c) / p_zoom; vec3 sum = vec3(0.0); float total = 0.0;
    for (int i = 0; i < 24; i++) {
        float k = float(i) / 24.0, w = i == 0 ? 1.0 : p_trail * (1.0 - k);
        sum += w * src(unrel(rot(-TAU * t_speed + k * p_trail * 0.6 * sign(p_speed)) * d, c)); total += w;
    }
    return sum / max(total, 0.001);
}
