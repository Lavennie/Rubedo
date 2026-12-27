float spread(vec2 uv, vec2 dir, float reach, vec2 jitter) {
    if (u_has_field == 0) return 0.0;
    float e = 0.0;
    for (int i = 0; i < 20; i++) {
        float k = float(i) / 20.0;
        vec2 q = uv - dir * reach * k / vec2(aspect(), 1.0) + jitter * k;
        e = max(e, texture(u_field, q).b * (1.0 - k));
    }
    return e;
}

vec3 effect(vec2 uv) {
    vec2 p = uv * vec2(aspect(), 1.0) * 7.0 / p_scale; float t = t_speed * 3.0;
    vec2 wob = vec2(fbm3(vec3(p + vec2(0.0, t), t * 0.3)), fbm3(vec3(p + vec2(8.0, t), t * 0.3))) - 0.5;
    float e;
    if (u_has_field == 1) e = spread(uv, normalize(vec2(0.0, -1.0) + flow(uv) * 2.0), p_reach, wob * 0.15);
    else {
        vec2 d = rel(uv, vec2(p_center_x, p_center_y)) + wob * 0.15;
        d.y *= d.y < 0.0 ? p_radius / (p_radius + p_reach) : 1.0;
        e = sat(1.0 - length(d) / (p_radius * 1.6));
    }
    float n = fbm3(vec3(p * 1.8 + vec2(wob.x * 4.0, t * 1.8), t));
    float wisp = pow(sat(1.0 - abs(n - 0.5) * 4.0), 2.0);
    float v = sat((e * 0.9 + wisp * 0.9 - 0.45) * p_intensity) * sat(e * 4.0);
    vec3 c = tex(uv) + p_color * e * 0.35 * p_intensity;
    c = screen(c, mix(p_color, p_core, smoothstep(0.5, 1.0, v)) * v);
    vec4 s = swarm(uv, 500.0, 3.0, vec2(0.0, -t_speed * 0.15), 0.02, 1, p_core, p_core, 0.0, 0.0, 4.0, u_time);
    return c + s.rgb * sat(e * 3.0) * p_sparks;
}
