vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c);
    vec2 q = d / p_radius; float r = length(q), a = atan(q.y, q.x), px = 1.5 / (p_radius * u_res.y);
    float veins = smoothstep(0.035, 0.0, abs(afbm(a, 6.0, r * 2.5) - 0.5)) * smoothstep(1.2, 2.4, r);
    vec3 col = mix(vec3(0.96, 0.95, 0.94), vec3(0.72, 0.62, 0.66), smoothstep(1.0, 2.6, r));
    col = mix(col, vec3(0.75, 0.25, 0.25), veins * 0.5);
    if (r < 1.0 + px) {
        float fib = fbm3(vec3(vec2(cos(a), sin(a)) * (22.0 + afbm(a, 4.0, r * 9.0) * 0.5), r * 3.5));
        vec3 iris = p_iris * (0.35 + 1.3 * fib) + vec3(0.9, 0.7, 0.3) * smoothstep(p_pupil + 0.3, p_pupil, r) * fib * 0.6;
        iris *= 1.0 - 0.7 * smoothstep(0.82, 1.0, r);
        iris = mix(vec3(0.01), iris, smoothstep(p_pupil - 0.03, p_pupil + 0.03, r + 0.02 * sin(a * 24.0)));
        col = mix(iris, col, sat((r - 1.0) / px + 0.5));
    }
    if (r < 1.25) {
        float z = sqrt(max(0.0, 1.0 - min(1.0, r * r / 1.5625)));
        vec2 m = q / 1.25 * mix(1.0, 1.0 / (0.55 + 0.45 * z), p_curve);
        vec3 pic = src(vec2(0.5) + m * vec2(0.5, 0.5));
        col = screen(col, pic * pic * p_reflect * smoothstep(1.25, 0.6, r));
        col += pow(sat(1.0 - length(q - vec2(-0.42, -0.45)) * 4.0), 2.0) * 0.9;
    }
    float k = fract(t_blink), shut = t_blink > 0.0 ? exp(-pow((k - 0.5) * 22.0, 2.0)) : 0.0;
    float x = d.x / (p_radius * 2.6), open_ = max(0.0, 1.0 - x * x) * p_radius * (1.25 - shut * 1.25);
    float top = -open_ * 0.95, bottom = open_;
    float lid = max(sat((top - d.y) * u_res.y * 0.5 + 0.5), sat((d.y - bottom) * u_res.y * 0.5 + 0.5));
    vec3 skin = p_skin * (0.85 + 0.2 * fbm(uv * 30.0)) * (1.0 - 0.35 * exp(-min(abs(d.y - top), abs(d.y - bottom)) * 25.0));
    float lash = sat(1.0 - abs(d.y - top) / (0.03 * p_radius + 0.006)) + sat(1.0 - abs(d.y - top + p_radius * 0.09) / (p_radius * 0.11)) * step(0.55, noise(vec2((d.x + d.y * 0.6) * 90.0, 3.0))) * step(d.y, top);
    col *= 1.0 - 0.5 * exp(-max(0.0, d.y - top) * 14.0);
    col = mix(col, skin, lid * p_lids);
    return mix(col, vec3(0.05, 0.02, 0.03), sat(lash) * p_lids * step(abs(x), 1.0));
}
