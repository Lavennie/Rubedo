vec3 effect(vec2 uv) {
    float f = floor(t_rate) + 1.0; vec3 shift = vec3(0.0);
    int count = int(p_density * 30.0);
    for (int i = 0; i < count; i++) {
        vec2 h = hash22(vec2(f, float(i))), k = hash22(vec2(float(i), f + 9.0));
        if (uv.y >= h.x && uv.y < h.x + 0.003 + h.y * 0.08) {
            float s = (k.x * 2.0 - 1.0) * p_amount * u_scale / u_res.x;
            int channel = int(k.y * 4.0);
            if (channel == 3) shift = vec3(s); else shift[channel] = s;
        }
    }
    vec2 bl = floor(uv * vec2(14.0, 9.0));
    if (hash21(bl + f * 3.0) < p_blocks * 0.15) shift += (hash21(bl + f) - 0.5) * p_amount * u_scale * 3.0 / u_res.x;
    return vec3(tex(fract(uv - vec2(shift.r, 0.0))).r, tex(fract(uv - vec2(shift.g, 0.0))).g, tex(fract(uv - vec2(shift.b, 0.0))).b);
}
