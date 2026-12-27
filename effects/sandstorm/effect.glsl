vec3 effect(vec2 uv) {
    vec2 p = rot(radians(p_angle)) * (uv * vec2(aspect(), 1.0));
    float n = fbm3(vec3(p * vec2(1.6, 4.0) - vec2(t_speed * 1.5, 0.0), u_time * 0.2));
    float m = fbm3(vec3(p * vec2(4.0, 11.0) - vec2(t_speed * 5.0, 0.0), u_time * 0.5));
    float a = sat((n * 0.8 + m * 0.4 - 0.25) * 2.0 * p_density) * energy(uv, 1.0);
    vec3 c = mix(tex(uv), p_color * (0.8 + 0.45 * m), a);
    vec4 s = swarm(uv, float(p_grains), 1.8, vec2(t_speed * 1.2, t_speed * 0.1), 0.01, 0, p_color * 0.55, p_color, 0.0, 0.0, 8.0, u_time * 4.0) * energy(uv, 1.0);
    return c * (1.0 - s.a) + s.rgb;
}
