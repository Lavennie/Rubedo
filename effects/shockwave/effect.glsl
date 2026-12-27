vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c);
    float t = fract(t_speed), r = length(d), x = (r - t * 1.6) / p_width;
    float ring = exp(-x * x) * (1.0 - t);
    vec2 o = d / max(r, 0.001) * x * ring * p_strength_px * u_scale * 2.0;
    return src(uv - o / u_res) + p_color * ring * p_flash;
}
