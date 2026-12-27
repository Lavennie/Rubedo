vec3 effect(vec2 uv) {
    vec3 col = tex(uv); vec2 p = rel(uv, vec2(p_center_x, p_center_y));
    for (int i = 0; i < p_count; i++) {
        vec2 h = hash22(vec2(float(i), 1.0)); float tt = t_rate + h.x, k = fract(tt), id = floor(tt);
        vec2 r = hash22(vec2(float(i), id + 2.0));
        float an = radians(p_angle + (r.x - 0.5) * p_spread), sp = p_power * (0.3 + 0.7 * r.y);
        vec2 v = vec2(cos(an), sin(an)) * sp;
        vec2 pos = v * k + vec2(0.0, p_gravity * 0.5 * k * k);
        vec2 vel = v + vec2(0.0, p_gravity * k);
        vec2 ax = vel / max(length(vel), 1e-4), q = p - pos;
        float along = clamp(dot(q, ax), -p_length * length(vel), 0.0);
        float d = length(q - ax * along) * u_res.y;
        col += mix(p_color, p_core, sat(1.0 - k * 2.5)) * exp(-d / (1.3 * u_scale + 0.4)) * (1.0 - k);
    }
    return col + p_color * exp(-length(p) * 14.0) * 0.8;
}
