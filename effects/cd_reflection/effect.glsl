vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c) / p_radius; float r = length(d), a = atan(d.y, d.x), px = 1.5 / (p_radius * u_res.y);
    vec3 back = mix(p_back, blur_disc(uv, 20.0 * u_scale) * 0.3, 0.5);
    if (r > 1.0 + px) return back;
    if (r < 0.125) return mix(back, p_color * 0.55, sat((r - 0.125) / px + 0.5));
    float turn = TAU * t_spin;
    vec2 q = vec2(0.5) + rot(-turn) * d * 0.55;
    vec3 col = p_color * (0.75 + 0.15 * sin(a * 2.0 - radians(p_light) * 2.0));
    col = mix(col, col * src(q) * 1.45, p_reflect * step(0.34, r));
    float l = radians(p_light), x = a - l;
    float lobe = pow(abs(cos(x)), 6.0);
    vec3 rainbow = 0.5 + 0.5 * cos(TAU * (r * 2.3 + vec3(0.0, 0.33, 0.67)) + x * 4.0);     // whole turns: no jump
    col = screen(col, rainbow * lobe * p_rainbow * 0.75 * step(0.36, r));
    col += pow(abs(cos(x)), 60.0) * 0.3;
    col += (noise(vec2(r * 500.0, 1.0)) - 0.5) * 0.06;
    if (r < 0.36) col = mix(col, vec3(0.78, 0.8, 0.85), 0.6) - 0.15 * sat(1.0 - abs(r - 0.34) / 0.01);
    col += 0.3 * sat(1.0 - abs(r - 0.985) / 0.012);
    return mix(col, back, sat((r - 1.0) / px + 0.5));
}
