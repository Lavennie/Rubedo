vec3 effect(vec2 uv) {
    float a = radians(p_angle), t = t_speed;
    vec2 dir = vec2(cos(a), sin(a)), f = flow(uv);
    if (length(f) > 0.05) dir = normalize(f);
    float e = energy(uv, 1.0) * (u_has_field == 1 ? max(sat(length(f) * 2.0), 0.6) : 1.0);
    vec2 side = vec2(-dir.y, dir.x), p = uv * vec2(aspect(), 1.0);
    vec2 q = vec2(dot(p, dir), dot(p, side)) / p_gusts;
    float gust = fbm3(vec3(q.x * 2.5 - t * 2.2, q.y * 4.0, t * 0.3));
    float flutter = noise(vec2(q.x * 14.0 - t * 12.0, q.y * 18.0)) - 0.5;
    vec2 o = (dir * smoothstep(0.25, 0.8, gust) + side * flutter * 0.6) * p_strength_px * u_scale * e / u_res;
    vec3 c = src(uv - o);
    if (p_smear > 0.0) {
        vec3 sum = c;
        for (int i = 1; i < 8; i++) sum += src(uv - o - dir * float(i) / 8.0 * p_smear * 60.0 * u_scale * gust * e / u_res);
        c = sum / 8.0;
    }
    float n = noise(vec2(q.x * 3.0 - t * 7.0 + noise(q * 3.0) * 1.5, q.y * 55.0));
    float line = smoothstep(0.66, 0.95, n) * smoothstep(0.35, 0.75, gust);
    c = mix(c, p_color, sat(line * p_streaks * e * 1.4));
    vec4 s = swarm(uv, float(p_leaves), 12.0, dir * t * 0.6, 0.04, 10, p_bits, p_bits, 0.0, 2.0, 5.0, u_time * 2.0) * e;
    return c * (1.0 - s.a) + s.rgb;
}
