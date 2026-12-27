vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c) / p_radius; float r = length(d), a = atan(d.y, d.x), px = 1.5 / (p_radius * u_res.y);
    float outer = p_style == 3 ? 1.0 + 0.025 * abs(sin(a * 12.0)) : 1.0;
    vec3 table = p_table * (0.85 + 0.3 * fbm(vec2(uv.x * 4.0, uv.y * 40.0)));
    table *= 1.0 - 0.6 * exp(-max(0.0, length(d - vec2(0.05, 0.08)) - 1.0) * 9.0);
    if (r > outer + px) return table;
    float well = smoothstep(0.70, 0.74, r);
    vec2 q = vec2(0.5) + d * 0.55 * (1.0 + 0.18 * r * r);
    vec3 col = mix(p_color, p_color * src(q) * 1.08, p_reflect * (1.0 - well * 0.75));
    float light = dot(normalize(d + 1e-4), vec2(-0.6, -0.8));
    col *= 1.0 + light * (0.16 * smoothstep(0.66, 0.74, r) * (1.0 - smoothstep(0.74, 0.84, r)) * -1.0 + 0.1 * smoothstep(0.92, 1.0, r));
    float band = sat(1.0 - abs(r - 0.87) / 0.045);
    if (p_style == 0) col = mix(col, vec3(0.85, 0.66, 0.25) * (1.1 + 0.5 * light * sin(a * 3.0)), sat(band * 3.0 - 1.0) + sat(1.0 - abs(r - 0.95) / 0.012));
    else if (p_style == 1) { vec2 f = vec2(fract(a / TAU * 16.0) - 0.5, (r - 0.86) * 2.6); vec3 s = sprite(5, f * 2.6, 0.08, 0.0, 0.0); col = mix(col, mix(p_rim, vec3(1.0, 0.85, 0.3), s.y), s.x * step(0.75, r)); }
    else col = mix(col, p_rim, sat(band * 2.0 - 0.5));
    col = mix(col, p_rim, sat(1.0 - abs(r - 0.985) / 0.02));
    float glare = exp(-pow((r - 0.55) * 7.0, 2.0)) * sat(light) + exp(-pow((r - 0.9) * 22.0, 2.0)) * sat(-light) * 0.7;
    col = screen(col, vec3(glare * 0.4 * p_gloss));
    return mix(col, table, sat((r - outer) / px + 0.5));
}
