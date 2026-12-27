vec3 effect(vec2 uv) {
    vec2 p = uv * u_res; float k = TAU / max(2.0, p_size * u_scale), t = t_speed * TAU, a = p_amount * u_scale * energy(uv, 1.0);
    return src(uv + a * vec2(sin(p.y * k + t) * sin(p.x * k * 0.37 + t * 0.7), 0.5 * sin(p.x * k * 0.8 - t) * sin(p.y * k * 0.51 + t)) / u_res);
}
