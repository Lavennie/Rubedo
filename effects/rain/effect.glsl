// streaks in slanted columns, three depths
vec4 streaks(vec2 uv, float count, float len, float width, float t, float slant, vec3 color) {
    vec4 acc = vec4(0.0); if (count < 0.5) return acc;
    float L = max(len * u_scale / u_res.y, 0.002);
    for (int l = 0; l < 3; l++) {
        float near = 0.5 + 0.25 * float(l);
        vec2 p = uv * vec2(aspect(), 1.0); p.x += p.y * slant;
        float columns = max(1.0, count * 0.33 * 0.55), cw = aspect() / columns;
        float x = p.x / cw + float(l) * 0.37, col = floor(x), h = hash21(vec2(col, float(l) * 9.0));
        float period = max(1.2 / 1.8, L * near * 1.5);
        float y = p.y - t * near * (0.85 + 0.3 * h) + h * 13.0, row = floor(y / period);
        for (int k = -1; k <= 1; k++) {
            float r = row + float(k);
            float cx = col + 0.15 + 0.7 * hash21(vec2(col, r + float(l))), cy = (r + hash21(vec2(r, col))) * period;
            float dy = (y - cy) / (L * near);
            float dx = abs(x - cx) * cw * u_res.y;
            float a = sat(width * near - dx + 0.5) * sat(dy + 1.0) * step(dy, 0.0) * (0.35 + 0.65 * (dy + 1.0)) * near;
            acc = acc * (1.0 - a) + vec4(color * a, a);
        }
    }
    return acc;
}

vec3 effect(vec2 uv) {
    vec4 s = streaks(uv, float(p_count), p_length, p_width * u_scale, t_speed, tan(radians(p_angle)), p_color);
    s *= p_opacity * energy(uv, 1.0);
    vec3 c = tex(uv) * (1.0 - p_darken * 0.5 * (1.0 - uv.y * 0.6));
    return c * (1.0 - s.a * 0.5) + s.rgb;
}
