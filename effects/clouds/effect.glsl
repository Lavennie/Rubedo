vec3 effect(vec2 uv) {
    vec2 p = uv * vec2(aspect(), 1.8) / p_scale * 2.2 - vec2(t_speed * 6.0, 0.0);
    float n = fbm3(vec3(p, u_time * 0.03)) * 0.75 + fbm(p * 4.0) * 0.25;
    float d = smoothstep(1.0 - p_cover - p_softness * 0.5, 1.0 - p_cover + p_softness * 0.5, n * 1.3 - 0.15);
    float area = u_has_field == 1 ? energy(uv, 1.0) : 1.0 - smoothstep(p_height - 0.2, p_height + 0.1, uv.y);
    float light = sat((n - fbm3(vec3(p + vec2(0.0, -0.18), u_time * 0.03))) * 5.0 + 0.6);
    return mix(tex(uv), mix(p_shade, p_color, light), d * area * p_opacity);
}
