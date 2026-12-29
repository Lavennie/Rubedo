vec3 effect(vec2 uv) {
    float e = energy(uv, 1.0), cell = p_size * u_scale * 1.6 / u_res.y;
    Water w = water(uv * vec2(aspect(), 1.0), cell, p_amount, t_speed + 3.0, p_running * e, 0.22);
    float blur = p_blur * u_scale * e * (1.0 - w.wet * 0.9);
    vec2 bend = vec2(w.side * w.wet * cell * 0.55 * p_refraction / aspect(), 0.0);
    vec3 glass = blur > 0.5 ? blur_disc(uv - bend, blur) : tex(uv - bend);
    glass += w.wet * (pow(sat(1.0 - abs(w.side + 0.55) * 3.0), 2.0) * 0.5 + pow(sat(1.0 - abs(w.side - 0.7) * 4.0), 2.0) * 0.25 + 0.05) * p_highlight;
    glass *= 1.0 - 0.32 * w.wet * pow(abs(w.side), 3.0);                 // the edges of a trail darken
    if (w.cover <= 0.0) return glass;
    float r2 = dot(w.lean, w.lean);
    vec3 inside = src(uv - w.lean * (0.35 + 0.65 * r2) * cell * 0.45 * p_refraction / vec2(aspect(), 1.0)) * p_color;
    inside *= 1.0 - 0.45 * pow(r2, 2.0) * sat(1.0 + w.lean.y);
    inside += pow(sat(1.0 - length(w.lean - vec2(-0.3, -0.42)) * 2.4), 2.0) * p_highlight;
    inside += 0.18 * sat(w.lean.y) * r2 * p_highlight;
    return mix(glass, inside, w.cover);
}
