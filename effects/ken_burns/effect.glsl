vec3 effect(vec2 uv) {
    float k = p_auto > 0.0 ? sat(u_time / p_auto) : p_progress; k = k * k * (3.0 - 2.0 * k);
    float z = mix(p_zoom1, p_zoom2, k);
    vec2 c = clamp(mix(vec2(p_x1, p_y1), vec2(p_x2, p_y2), k), vec2(0.5 / z), vec2(1.0 - 0.5 / z));
    return tex(c + (uv - 0.5) / z);
}
