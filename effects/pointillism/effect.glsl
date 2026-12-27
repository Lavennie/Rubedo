vec3 effect(vec2 uv) {
    float s = max(2.0, p_size * u_scale); vec2 p = uv * u_res / s;
    float boil = floor(u_time * p_boil);
    vec3 col = mix(p_canvas, blur_disc(uv, s), 0.55); float top = -1.0;
    for (int layer = 0; layer < 2; layer++) {
        vec2 q = p + float(layer) * 0.5, n = floor(q);
        for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
            vec2 g = n + vec2(i, j), id = g + float(layer) * 57.0 + boil * 13.0, h = hash22(id);
            float prio = hash21(id + 1.0); if (prio < top) continue;
            vec2 o = g + 0.5 + (h - 0.5) * p_jitter;
            if (length(q - o) < 0.52 + 0.2 * h.x) {
                top = prio; vec3 c = src((o - float(layer) * 0.5) * s / u_res);
                vec3 k = rgb2hsv(c); k.x = fract(k.x + (h.y - 0.5) * 0.07); k.y = sat(k.y * p_vivid); col = hsv2rgb(k) * (0.9 + 0.2 * h.x);
            }
        }
    }
    return col;
}
