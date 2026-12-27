vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c) / p_radius; float r = length(d), px = 1.5 / (p_radius * u_res.y);
    vec3 back = tex(uv) * (1.0 - p_outside);
    back += p_color * exp(-max(0.0, r - 1.0) * 6.0) * 0.25;
    vec2 st = vec2(d.x, (d.y - 1.12) * 3.2);
    back = mix(back, vec3(0.13, 0.08, 0.16) + p_color * 0.15 * sat(1.0 - length(st - vec2(-0.3, -0.2))), sat((1.0 - length(st / vec2(0.85, 1.0))) * 8.0));
    if (r > 1.0 + px) return back;
    float z = sqrt(max(0.0, 1.0 - r * r));
    vec3 col = src(unrel(-d * p_radius * (0.55 + 0.75 * r * r), c) );
    float t = t_speed * 2.0;
    float n = fbm3(vec3(d * 2.2 + vec2(fbm(d * 2.0 + t * 0.3), 0.0), t * 0.4));
    col = screen(col, p_color * smoothstep(0.45, 0.85, n) * p_mist * (1.0 - r * 0.5) * 1.6);
    col = col * (0.75 + 0.25 * z) + p_color * pow(r, 5.0) * 0.55;
    col += pow(sat(1.0 - length((d - vec2(-0.4, -0.48)) * vec2(1.0, 1.5)) * 2.2), 2.0) * 0.85;
    return mix(col, back, sat((r - 1.0) / px + 0.5));
}
