vec3 effect(vec2 uv) {
    int ks[8] = int[](3, 42, 43, 41, 44, 38, 34, 39);
    int kind = ks[p_kind];
    vec2 move = rot(radians(p_angle)) * vec2(0.0, 0.12) * t_speed;
    vec4 s = swarm(uv, float(p_count), p_size, move, p_sway, kind, p_color, p_color2, p_rainbow, 0.0, 3.0, u_time + t_speed);
    s *= p_opacity * energy(uv, 1.0);
    vec3 c = tex(uv) * (1.0 - s.a) + s.rgb;
    if (p_glow > 0.0) {
        vec4 halo = swarm(uv, float(p_count), p_size * 3.0, move, p_sway, 1, p_color, p_color, p_rainbow, 0.0, 3.0, u_time + t_speed);
        c += halo.rgb * p_glow * 0.7 * energy(uv, 1.0);
    }
    return c;
}
