vec3 effect(vec2 uv) {
    int kind = p_shape == 0 ? 1 : p_shape == 1 ? 0 : 4;
    float size = p_size * (p_shape == 0 ? 2.0 : p_shape == 2 ? 2.5 : 1.0);
    vec4 s = swarm(uv, float(p_count), size, vec2(t_wind, t_speed), 0.012, kind, p_color, p_color, p_rainbow, p_shape == 2 ? 0.5 : 0.0, 1.0, t_speed * 20.0);
    s *= energy(uv, 1.0);
    return tex(uv) * (1.0 - s.a) + s.rgb;
}
