vec3 effect(vec2 uv) {
    float t = t_speed * TAU * 0.5, x = uv.x * aspect();
    float surf = p_level + p_waves * (sin(x * 11.0 + t) + 0.6 * sin(x * 23.0 - t * 1.3) + 0.8 * (noise(vec2(x * 7.0 - t, t * 0.3)) - 0.5));
    float depth = uv.y - surf;
    float m = u_has_field == 1 ? energy(uv, 0.0) : sat(depth * u_res.y + 0.5);
    float deep = u_has_field == 1 ? m * 0.6 : sat(depth * 2.0);
    vec2 q = vec2(x, uv.y) * 9.0 + flow(uv) * t;
    vec2 w = vec2(fbm3(vec3(q, t * 0.35)), fbm3(vec3(q + 13.0, t * 0.35))) - 0.5;
    vec3 c = tex(uv);
    if (m <= 0.0) return c;
    vec3 under = src(uv + w * 0.05 * p_refraction);
    under = mix(under, under * p_color * 1.6, p_tint_amount) * (1.0 - deep * 0.35 * p_tint_amount);
    under = mix(under, p_color * 0.5, deep * p_tint_amount * 0.6);
    vec3 v1 = voronoi(q * 1.3 + w * 2.0, t * 1.2);
    float caust = pow(sat(1.0 - (v1.y - v1.x) * 1.8), 4.0);
    under += p_light * caust * p_caustics * 0.4 * (1.0 - deep * 0.6);
    c = mix(c, under, m);
    if (u_has_field == 0) {
        float line = exp(-abs(depth) * u_res.y / (3.0 * u_scale + 1.0));
        float froth = smoothstep(0.45, 0.8, noise(vec2(x * 90.0 - t * 4.0, depth * 200.0))) * sat(1.0 - abs(depth - 0.012) * 70.0);
        c = mix(c, p_light, sat(line * 0.8 + froth) * p_foam);
    }
    return c;
}
