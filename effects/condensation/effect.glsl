vec3 effect(vec2 uv) {
    float wiped = energy(uv, 0.0), cell = 0.052 * p_drop_size;
    Water w = water(uv * vec2(aspect(), 1.0), cell, p_drops * 0.75, t_speed + 3.0, p_drops * 1.2, p_refog);
    float clear = sat(max(wiped, max(w.wet * 0.95, w.cover)));
    vec3 c = blur_disc(uv, p_blur * u_scale * (1.0 - clear));
    float grain = noise(uv * u_res / (2.0 * u_scale + 0.5));
    float speckle = smoothstep(0.62, 0.95, noise(uv * u_res / (5.0 * u_scale + 0.5)));     // the finest beads of steam
    vec3 steam = p_color * (0.93 + 0.14 * grain) + speckle * 0.12;
    c = mix(c, steam, p_fog * 0.62 * (1.0 - clear) * (0.8 + 0.4 * fbm(uv * 5.0)));
    if (w.cover > 0.0) {
        float r2 = dot(w.lean, w.lean);
        vec3 inside = src(uv - w.lean * (0.3 + 0.7 * r2) * cell * 0.45 / vec2(aspect(), 1.0));
        inside *= 1.0 - 0.4 * r2 * r2 * sat(1.0 + w.lean.y);
        inside += pow(sat(1.0 - length(w.lean - vec2(-0.3, -0.42)) * 2.4), 2.0) * 0.9 + 0.15 * sat(w.lean.y) * r2;
        c = mix(c, inside, w.cover);
    }
    return c;
}
