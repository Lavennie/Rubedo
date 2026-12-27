vec3 effect(vec2 uv) {
    float b = fract(t_bpm / 60.0);
    float beat = exp(-b * 14.0) + 0.7 * exp(-abs(b - 0.22) * 16.0) * step(0.18, b);
    beat = min(beat, 1.0);
    vec3 c = src((uv - 0.5) / (1.0 + p_zoom * beat) + 0.5);
    float m = mix(1.0, smoothstep(0.15, 0.75, length(uv - 0.5)), p_edge);
    return mix(c, p_color, p_intensity * beat * m);
}
