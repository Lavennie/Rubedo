// the old picture collapses to a line like a switched off tube, and the new one switches on
vec4 tube(vec2 uv, float k, bool second) {
    float h = 1.0 - smoothstep(0.0, 0.6, k) * 0.995;
    float w = 1.0 - smoothstep(0.55, 1.0, k);
    vec2 q = (uv - 0.5) / vec2(max(w, 0.001), max(h, 0.001)) + 0.5;
    vec4 col = second ? to_in(q) : from_in(q);
    float hot = smoothstep(0.0, 0.6, k) * p_glow;
    col.rgb += hot * col.a * 1.2;
    float line = exp(-abs(uv.y - 0.5) * 120.0) * step(abs(uv.x - 0.5), w * 0.5) * hot * (1.0 - smoothstep(0.85, 1.0, k));
    col = layer_over(vec4(vec3(line), line), col);
    return layer_over(col, vec4(0.0, 0.0, 0.0, smoothstep(0.0, 0.1, k)));
}
vec4 transition(vec2 uv, float t) {
    return t < 0.5 ? tube(uv, t * 2.0, false) : tube(uv, (1.0 - t) * 2.0, true);
}
