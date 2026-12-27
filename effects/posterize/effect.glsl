vec3 effect(vec2 uv) {
    float n = float(p_levels - 1);
    vec3 c = p_smooth_px > 0.0 ? blur_disc(uv, p_smooth_px * u_scale) : tex(uv);
    return floor(c * n + 0.5) / n;
}
