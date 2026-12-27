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
    float t = t_speed * 2.0;
    vec2 p = uv * vec2(aspect(), 1.0) * 6.0 / p_size;
    vec2 w = vec2(fbm3(vec3(p * 0.8 + vec2(0.0, t * 0.6), t * 0.2)), fbm3(vec3(p * 0.8 + vec2(4.0, t * 0.6), t * 0.2))) - 0.5;
    vec2 dir = normalize(vec2(0.0, -1.0) + flow(uv) * 2.0);
    float e;
    if (u_has_field == 1) e = spread(uv, dir, p_rise, w * 0.3 * p_curl);
    else {
        vec2 d = rel(uv, vec2(p_center_x, p_center_y));
        float h = -d.y, k = sat(h / p_rise);
        float x = d.x + w.x * p_curl * 0.5 * k;
        e = step(-p_radius, h) * sat(1.0 - abs(x) / (p_radius + k * p_rise * 0.35)) * (1.0 - k) * sat((h + p_radius) / p_radius);
        e = sat(e * 1.8);
    }
    float n = fbm3(vec3(p * 1.7 + w * p_curl * 3.0 + vec2(0.0, t * 1.4), t * 0.35));
    float a = sat(e * smoothstep(0.3, 0.75, n) * 1.7 * p_density);
    float light = sat((n - fbm3(vec3(p * 1.7 + w * p_curl * 3.0 + vec2(0.15, t * 1.4 + 0.2), t * 0.35))) * 5.0 + 0.55);
    return mix(tex(uv), mix(p_shade, p_color, light), a);
}
