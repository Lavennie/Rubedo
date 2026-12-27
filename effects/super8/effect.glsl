vec3 effect(vec2 uv) {
    vec3 c = p_soft > 0.0 ? blur_disc(uv, p_soft * u_scale) : tex(uv);
    c = c * (1.0 + vec3(0.14, 0.02, -0.14) * p_warm) * 0.92 + 0.05;
    c = screen(c, vec3(1.0, 0.4, 0.1) * p_leak * smoothstep(0.55, 1.0, uv.x + 0.2 * sin(u_time * 0.7)) * 0.6);
    vec2 p = uv * vec2(aspect(), 1.0);
    if (p_rec == 1 && fract(u_time) < 0.6) c = mix(c, vec3(1.0, 0.1, 0.1), sat((0.018 - length(p - vec2(0.09, 0.09))) * u_res.y));
    if (p_frame == 1) {
        vec2 d = abs(uv - 0.5), e = d * vec2(aspect(), 1.0), lim = vec2(0.44 * aspect(), 0.42);
        float corner = step(lim.x - 0.07, e.x) * step(lim.y - 0.07, e.y) * step(e.x, lim.x) * step(e.y, lim.y);
        corner *= max(step(lim.x - 0.006, e.x), step(lim.y - 0.006, e.y));
        c = mix(c, vec3(1.0), corner * 0.85);
    }
    return c;
}
