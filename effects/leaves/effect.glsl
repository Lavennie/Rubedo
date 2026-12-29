vec3 effect(vec2 uv) {
    int kinds[3] = int[](17,10,-1);
    int kind = p_type == 3 ? 43 : p_type == 4 ? 12 : p_type == 5 ? 18 : kinds[p_type] < 0 ? -1 : kinds[p_type];
    vec2 move = rot(radians(p_angle)) * vec2(0.08, 0.16) * t_speed;
    vec4 s;
    if (kind >= 0) s = swarm(uv, float(p_count), p_size, move, p_sway, kind, p_color, p_color2, p_rainbow, 0.9, 3.0, u_time + t_speed);
    else {
        s = vec4(0.0);
        int all[2] = int[](17,10);
        for (int i = 0; i < 2; i++) {
            vec3 own = hsv2rgb(vec3(fract(rgb2hsv(p_color).x + float(i) * 0.17), rgb2hsv(p_color).y, rgb2hsv(p_color).z));
            vec4 q = swarm(uv, float(p_count) / 2.0, p_size, move, p_sway, all[i], own, p_color2, p_rainbow, 0.9, 7.0 * float(i), u_time + t_speed);
            s = s * (1.0 - q.a) + q;
        }
    }
    s *= p_opacity * energy(uv, 1.0);
    vec3 c = tex(uv) * (1.0 - s.a) + s.rgb;
    if (p_glow > 0.0) {
        vec4 halo = swarm(uv, float(p_count), p_size * 3.0, move, p_sway, 1, p_color, p_color, p_rainbow, 0.0, 3.0, u_time + t_speed);
        c += halo.rgb * p_glow * 0.7 * energy(uv, 1.0);
    }
    return c;
}
