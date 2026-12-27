vec3 effect(vec2 uv) {
    float a = radians(p_angle);
    vec2 move = vec2(-sin(a), cos(a)) * t_speed;
    vec4 s = vec4(0.0);
    for (int i = 0; i < 4; i++) {
        vec4 q = swarm(uv, float(p_count), p_size, move - vec2(-sin(a), cos(a)) * float(i) * 0.006, 0.0, 0, p_color, p_color, 0.0, 0.0, 2.0, 0.0) * (1.0 - float(i) * 0.24);
        s += q * (1.0 - s.a);
    }
    s *= energy(uv, 1.0);
    return tex(uv) * (1.0 - s.a) + s.rgb;
}
