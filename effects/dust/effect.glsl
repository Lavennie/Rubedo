vec3 effect(vec2 uv) {
    int kind = 0;
    vec2 move = rot(radians(p_angle)) * vec2(0.02, 0.015) * t_speed;
    vec4 s = swarm(uv, float(p_count), p_size, move, p_sway, kind, p_color, p_color2, p_rainbow, 0.0, 3.0, u_time + t_speed);
    s *= 0.55 + 0.45 * sin(u_time * 5.0 + noise(uv * 40.0) * 20.0);
    s *= p_opacity * energy(uv, 1.0);
    vec3 c = tex(uv) * (1.0 - s.a) + s.rgb;
    if (p_glow > 0.0) {
        vec4 halo = swarm(uv, float(p_count), p_size * 3.0, move, p_sway, 1, p_color, p_color, p_rainbow, 0.0, 3.0, u_time + t_speed);
        c += halo.rgb * p_glow * 0.7 * energy(uv, 1.0);
    }
    return c;
}
