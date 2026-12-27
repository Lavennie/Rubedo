vec3 effect(vec2 uv) {
    float amp = p_amplitude * u_scale * energy(uv, 1.0), k = TAU / max(1.0, p_wavelength * u_scale), phase = TAU * t_speed;
    vec2 p = uv * u_res, d;
    if (p_style == 0) d = amp * vec2(sin(p.y * k - phase), sin(p.x * k * 0.8 - phase));
    else {
        vec2 r = p - vec2(p_center_x, p_center_y) * u_res; float len = length(r);
        d = r * amp * sin(len * k - phase) / max(len, 1.0) * min(len * k, 1.0);
    }
    return src(uv + d / u_res);
}
