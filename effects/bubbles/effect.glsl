// colour and coverage of one soap bubble; d is relative to its radius
vec4 bubble(vec2 d, vec2 uv, float rpx, float seed, int style, vec3 tint, float t) {
    float r = length(d), px = 1.4 / max(rpx, 1.0);
    if (r > 1.0 + px) return vec4(0.0);
    float z = sqrt(max(0.0, 1.0 - r * r)), cover = sat((1.0 - r) / px + 0.5);
    float film = fbm3(vec3(d * 1.6 + seed * 10.0, t * 0.25));
    vec3 irid = 0.5 + 0.5 * cos(TAU * (film * 2.2 + r * 0.8 + seed + vec3(0.0, 0.33, 0.67)));
    float rim = pow(sat(r), 3.5);
    vec3 refr = src(uv - d * (1.0 - z) * rpx * 0.55 / u_res);
    vec3 col; float a = cover;
    float hl = pow(sat(1.0 - length((d - vec2(-0.42, -0.45)) * vec2(1.0, 1.4)) * 2.6), 1.5) + 0.5 * pow(sat(1.0 - length(d - vec2(0.45, 0.5)) * 4.0), 2.0);
    if (style == 0) col = mix(refr, irid, rim * 0.75 + 0.08) + hl;
    else if (style == 1) col = refr * mix(vec3(1.0), tint * 1.5, 0.35 + 0.4 * rim) + tint * rim * 0.5 + hl;
    else if (style == 2) { col = mix(tint * 0.45, tint, z) + hl; a *= 0.85; }
    else if (style == 3) { col = refr + tint * exp(-abs(r - 0.93) * 25.0) * 1.2 + tint * rim * 0.35 + hl * 0.6; }
    else { col = mix(refr, mix(vec3(1.0), irid, 0.5), rim * 0.9) + hl; a *= 0.3 + 0.7 * sat(rim + hl + 0.15); }
    return vec4(col, a);
}

vec3 effect(vec2 uv) {
    vec3 c = tex(uv); if (p_count == 0) return c;
    vec2 p = uv * vec2(aspect(), 1.0); float R = p_size * u_scale / u_res.y;
    for (int i = 0; i < p_count; i++) {
        vec2 h = hash22(vec2(float(i), 3.0)); float h2 = hash21(vec2(float(i), 8.0));
        float r = R * mix(1.0, 0.25 + 1.5 * h2 * h2, p_variety);
        float x = fract(h.x + t_wind * (0.6 + h2) / aspect()) * (aspect() + 4.0 * R) - 2.0 * R + sin(u_time * (0.6 + h.y) + h2 * TAU) * p_sway;
        float y = fract(h.y - t_speed * (0.5 + h2)) * (1.0 + 4.0 * R) - 2.0 * R;
        vec2 d = (p - vec2(x, y)) / r;
        if (dot(d, d) > 1.2) continue;
        d *= 1.0 + 0.03 * sin(u_time * 3.0 + h2 * 20.0) * vec2(1.0, -1.0);
        vec4 b = bubble(d, uv, r * u_res.y, h2, p_style, p_color, u_time);
        c = mix(c, b.rgb, b.a * p_opacity * energy(uv, 1.0));
    }
    return c;
}
