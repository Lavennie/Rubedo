vec3 effect(vec2 uv) {
    vec2 p = uv * vec2(aspect(), 1.0) / p_scale * 2.5 - flow(uv) * 0.6 * sin(u_time * 0.7);
    float drift = t_speed * 8.0, ev = u_time * 0.08 * p_billow;
    vec2 warp = vec2(fbm3(vec3(p + vec2(drift * 0.5, 0.0), ev)), fbm3(vec3(p + 7.0, ev))) - 0.5;
    float n = fbm3(vec3(p * vec2(1.0, p_style == 3 ? 3.0 : 1.6) - vec2(drift, 0.0) + warp * 1.6, ev));
    float m = fbm3(vec3(p * 2.3 - vec2(drift * 1.7, 0.0) - warp, ev + 4.0));
    float d = n * 0.7 + m * 0.3;
    if (p_style == 0) d = smoothstep(0.25, 0.75, d);
    else if (p_style == 1) d = 0.35 + 0.45 * d;
    else if (p_style == 2) d = smoothstep(0.38, 0.62, d) * 1.25;
    else d = pow(sat(1.0 - abs(d - 0.5) * 6.0), 2.0);
    float area = u_has_field == 1 ? energy(uv, 1.0) * 1.3 : sat((uv.y - p_height + (n - 0.5) * 0.35) * 2.5);
    float a = sat(d * p_density * 1.8 * area);
    return mix(tex(uv), p_color * (0.9 + 0.2 * m), a);
}
