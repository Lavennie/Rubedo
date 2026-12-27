vec3 effect(vec2 uv) {
    float t = t_speed * 3.0, m;
    vec2 dir = normalize(vec2(0.0, 1.0) + flow(uv) * 3.0);
    vec2 side = vec2(-dir.y, dir.x), p = uv * vec2(aspect(), 1.0);
    vec2 q = vec2(dot(p, side), dot(p, dir)) / p_scale;
    if (u_has_field == 1) m = energy(uv, 0.0);
    else { float w = (noise(vec2(uv.y * 8.0 - t * 2.0, 3.0)) - 0.5) * 0.03;
           m = smoothstep(p_x1 - 0.02, p_x1 + 0.02, uv.x + w) * (1.0 - smoothstep(p_x2 - 0.02, p_x2 + 0.02, uv.x + w)) * step(p_y1, uv.y); }
    float n = fbm3(vec3(q.x * 40.0, q.y * 5.0 - t * 2.0, t * 0.2));
    float m2 = noise(vec2(q.x * 110.0, q.y * 14.0 - t * 7.0));
    vec3 c = src(uv + side * (n - 0.5) * 0.05 * p_refraction * m);
    float streak = smoothstep(0.45, 0.8, n) * 0.8 + smoothstep(0.65, 0.95, m2) * 0.7;
    c = mix(c, c * p_color * 1.3, m * 0.35 * p_intensity);
    return mix(c, mix(p_color, vec3(1.0), 0.6), sat(streak * m * p_intensity));
}
