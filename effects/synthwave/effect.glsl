vec3 effect(vec2 uv) {
    vec3 c = tex(uv); float l = luma(c);
    vec3 grade = mix(mix(vec3(0.07, 0.0, 0.2), vec3(0.75, 0.1, 0.65), l * 1.8), vec3(0.3, 1.0, 1.0), sat(l * 1.8 - 0.9));
    c = mix(c, grade, p_amount);
    vec2 d = rel(uv, vec2(0.5, p_horizon - 0.12)); float r = length(d);
    float stripes = step(0.35, fract(d.y * 28.0)) + step(d.y, 0.02);
    float disc = sat((0.2 - r) * u_res.y) * sat(stripes) * step(uv.y, p_horizon);
    c = mix(c, mix(p_sun_color, p_color, sat(d.y * 3.0 + 0.4)), disc * p_sun) + p_sun_color * exp(-abs(r - 0.2) * 20.0) * 0.25 * p_sun * step(uv.y, p_horizon);
    float below = uv.y - p_horizon;
    if (below > 0.0 && p_grid > 0.0) {
        float z = 0.12 / (below + 0.004), x = (uv.x - 0.5) * aspect() * z * 4.0;
        float fx = abs(fract(x) - 0.5), fz = abs(fract(z * 3.0 + t_speed) - 0.5);
        float lines = max(sat(1.0 - (0.5 - fx) / (z * 0.03 + 0.01)), sat(1.0 - (0.5 - fz) / (z * z * 0.02 + 0.02)));
        float fade = sat(below * 8.0);
        c = mix(c, mix(c * 0.25, vec3(0.05, 0.0, 0.12), 0.5), p_grid * fade);
        c += p_color * lines * p_grid * fade * (0.7 + p_glow * 0.5);
    }
    return c + p_color * exp(-abs(below) * 60.0) * p_grid * p_glow * 0.8;
}
