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
    vec2 p = uv * vec2(aspect(), 1.0) * 6.0 / p_scale;
    float t = t_speed * 3.0;
    vec2 wob = vec2(fbm3(vec3(p * 1.1 + vec2(0.0, t * 1.4), t * 0.4)), fbm3(vec3(p * 1.1 + vec2(5.0, t * 1.4), t * 0.4))) - 0.5;
    vec2 dir = normalize(vec2(0.0, -1.0) + flow(uv) * 2.0);
    float e, near;
    if (u_has_field == 1) {
        vec2 j = wob * 0.16 * p_turbulence;
        e = spread(uv, dir, p_height, j);
        near = spread(uv, dir, p_height * 1.8, j * 0.3);
    } else {
        float d = (1.0 - uv.y) / p_height + wob.y * 0.6 * p_turbulence;
        e = sat(1.0 - d); near = sat(1.0 - d * 0.55);
    }
    float n = fbm3(vec3(p * vec2(1.6, 1.0) + vec2(wob.x * 3.0 * p_turbulence, t * 2.2), t * 0.7));
    float f = sat((e * 1.05 + (n - 0.6) * 1.9 * p_turbulence) * p_intensity * 0.85) * sat(e * 6.0);
    vec3 flame = mix(p_edge, p_color, smoothstep(0.2, 0.55, f));
    flame = mix(flame, p_core, smoothstep(0.72, 1.0, f));
    vec2 shimmer = wob * 0.025 * p_heat * near;
    vec3 c = src(uv + shimmer);
    c += p_color * near * p_light * 0.55 * (0.8 + 0.4 * noise(vec2(t * 3.0, 0.0)));
    float a = smoothstep(0.08, 0.4, f);
    return mix(c, flame, a) + flame * a * 0.25;
}
