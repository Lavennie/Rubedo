vec3 effect(vec2 uv) {
    float f = floor(u_time * 18.0);
    vec2 q = uv + (hash22(vec2(f, 2.0)) - 0.5) * p_jitter * 2.0 * u_scale / u_res;
    vec3 c = src(q); float l = luma(c);
    c = mix(c, l * p_tint * 1.25, p_sepia);
    c *= 1.0 + (hash11(f) - 0.5) * 0.35 * p_flicker;
    for (int i = 0; i < 4; i++) {
        vec2 h = hash22(vec2(f, float(i) + 5.0));
        if (hash11(f * 3.0 + float(i)) < p_scratches) {
            float x = h.x + (noise(vec2(uv.y * 3.0, f + float(i))) - 0.5) * 0.02;
            c += (h.y > 0.5 ? 0.45 : -0.45) * sat(1.3 * u_scale + 0.3 - abs(uv.x - x) * u_res.x);
        }
    }
    vec2 p = uv * vec2(aspect(), 1.0) * 22.0, n = floor(p); vec2 h = hash22(n + f * 7.0);
    if (hash21(n + f * 13.0) < p_dust * 0.05) c *= smoothstep(0.05 + 0.1 * h.x, 0.16 + 0.1 * h.x, length(fract(p) - 0.5 + (h - 0.5) * 0.4) + noise(p * 5.0) * 0.12);
    return c * (1.0 - p_vignette * smoothstep(0.3, 0.75, length(uv - 0.5)));
}
