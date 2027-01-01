vec3 effect(vec2 uv) {
    vec2 d = texture(u_warp, uv).rg * p_amount;
    if (p_play == 1) d *= 0.5 + 0.5 * cos(TAU * t_rate);     // full, flat, full
    else if (p_play == 2) d *= 0.5 - 0.5 * cos(TAU * t_rate);
    if (p_wobble > 0.0) {
        float a = sin(TAU * t_speed + noise(uv * 6.0) * 4.0) * p_wobble;
        d = d * (1.0 + a) + vec2(-d.y, d.x) * sin(TAU * t_speed * 0.8 + uv.y * 20.0) * p_wobble * 0.5;
    }
    return src(uv + d);
}
