vec3 effect(vec2 uv) {
    if (p_count == 0) return tex(uv);
    int kinds[13] = int[](0, 14, 3, 2, 34, 35, 30, 36, 43, 41, 42, 46, 44);
    float R = p_size * u_scale / u_res.y, a = radians(p_angle);
    vec3 light = vec3(0.0); vec2 p = uv * vec2(aspect(), 1.0);
    vec2 span = vec2(aspect(), 1.0) + R * 3.0;
    for (int i = 0; i < p_count; i++) {
        vec2 h = hash22(vec2(float(i), 2.0)); float h2 = hash21(vec2(float(i), 6.0));
        float r = R * (0.35 + 0.9 * h2);
        vec2 pos = mod(h * span + vec2(cos(a), sin(a)) * t_speed * 0.15 * (0.4 + h2), span) - R * 1.5;
        vec2 d = (p - pos) / r;
        if (dot(d, d) > 2.5) continue;
        float soft = max(p_softness, 1.5 / (r * u_res.y));
        float cover, rim;
        if (p_shape == 0) { float q = length(d); cover = 1.0 - smoothstep(1.0 - soft, 1.0 + soft, q); rim = exp(-abs(q - 1.0 + soft) * 9.0); }
        else { cover = sprite(kinds[p_shape], d, soft, 0.0, 0.0).x; rim = 0.0; }
        float tw = 1.0 - p_twinkle * (0.5 + 0.5 * sin(u_time * (1.0 + 3.0 * h.y) + h.x * 30.0));
        vec3 col = mix(mix(p_color, p_color2, step(0.6, h.y)), hsv2rgb(vec3(h.x, 0.65, 1.0)), p_rainbow);
        light = screen(light, col * cover * (0.65 + 0.55 * rim) * p_opacity * tw * (0.5 + 0.5 * h2));
    }
    return screen(tex(uv), light * energy(uv, 1.0));
}
