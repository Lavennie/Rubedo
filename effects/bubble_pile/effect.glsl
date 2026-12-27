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
    vec3 c = tex(uv);
    float fill = sat(p_fill * (t_rate > 0.0 ? 0.0 : 1.0) + t_rate);
    if (fill <= 0.0) return c;
    float R = p_size * u_scale / u_res.y, cw = R * 1.35, chh = R * 1.15;
    vec2 p = uv * vec2(aspect(), 1.0);
    float rows = 1.0 / chh, row0 = floor((1.0 - p.y) / chh);
    for (int j = 2; j >= -1; j--) {
        float row = row0 + float(j); if (row < 0.0) continue;
        for (int i = -1; i <= 1; i++) {
            float colx = floor(p.x / cw) + float(i);
            vec2 id = vec2(colx, row), h = hash22(id); float h2 = hash21(id + 4.0);
            float born = (row + h.x * 2.2 + noise(vec2(colx * 0.35, 2.0)) * 3.0) / (rows + 3.0);
            float age = (fill * 1.15 - born) * 12.0;
            if (age <= 0.0) continue;
            float r = R * mix(0.85, 0.45 + 0.8 * h2, p_variety);
            vec2 pos = vec2((colx + 0.5 + (h.x - 0.5) * 0.7 + 0.5 * mod(row, 2.0)) * cw, 1.0 - (row + 0.45 + (h.y - 0.5) * 0.5) * chh);
            float fall = sat(age);
            pos.y -= (1.0 - fall * fall) * (1.0 - pos.y + 0.15);
            pos.y += sin(age * 7.0) * exp(-age * 2.0) * 0.02 * p_settle;
            pos.x += sin(u_time * 1.3 + h2 * TAU) * R * 0.08 * p_settle;
            vec2 d = (p - pos) / r;
            if (dot(d, d) > 1.2) continue;
            vec4 b = bubble(d, uv, r * u_res.y, h2, p_style, p_color, u_time);
            c = mix(c, b.rgb, b.a * p_opacity * energy(uv, 1.0));
        }
    }
    return c;
}
