vec3 combine(vec2 uv, vec3 light, float cover) {
    vec3 c = tex(uv) * (1.0 - p_darken);
    light *= p_opacity; cover = sat(cover) * p_opacity;
    if (p_blend == 0) return screen(c, light);
    if (p_blend == 1) return c + light;
    if (p_blend == 2) return c * (1.0 - cover) + light;
    return c + light * (1.0 - smoothstep(0.15, 0.6, luma(tex(uv))));
}

vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c); float r = max(length(d), 1e-4), R = p_radius;
    vec2 bent = d * (1.0 - p_pull * R * R * 2.2 / (r * r + R * R * 0.4));
    vec3 col = src(unrel(bent, c)) * (1.0 - p_darken) * smoothstep(R * 0.96, R * 1.04, r);
    vec2 q = rot(0.25) * d; q.y *= 3.2; float rr = length(q) / R, a = atan(q.y, q.x);
    float swirl = noise(vec2(rr * 5.0, a * 3.0 - t_spin * 9.0 + rr * 4.0)) * 0.7 + noise(vec2(rr * 14.0, a * 8.0 - t_spin * 20.0)) * 0.3;
    float band = smoothstep(1.15, 1.6, rr) * exp(-max(0.0, rr - 1.6) * 1.3);
    float front = (rot(0.25) * d).y > 0.0 || r > R * 1.02 ? 1.0 : 0.0;
    vec3 light = p_color * band * (0.35 + 1.5 * swirl) * p_disk * front;
    light += mix(p_color, vec3(1.0), 0.5) * exp(-abs(r - R * 1.09) / (R * 0.05)) * 0.9 * p_disk;
    return mix(col, screen(col, light), p_opacity);
}
