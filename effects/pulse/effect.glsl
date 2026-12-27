vec3 effect(vec2 uv) {
    float beat = exp(-5.0 * fract(t_bpm / 60.0));
    return src((uv - 0.5) / (1.0 + p_zoom * beat) + 0.5) + p_color * p_flash * beat;
}
