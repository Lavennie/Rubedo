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
    float step_ = floor(t_lightning), f = fract(t_lightning);
    float flash = step(0.35, hash11(step_ + 2.0)) * (exp(-f * 14.0) + 0.7 * exp(-abs(f - 0.14) * 30.0)) * step(0.0001, t_lightning);
    vec3 c = tex(uv) * (1.0 - p_darkness * 0.6) * mix(vec3(1.0), vec3(0.75, 0.82, 1.0), p_darkness);
    float x = p_x1 + (hash11(step_ * 3.0) - 0.5) * 0.4;
    float path = x + (fbm(vec2(uv.y * 7.0, step_)) - 0.5) * 0.25 * uv.y * 2.0;
    float bolt = exp(-abs(uv.x - path) * aspect() * 160.0) + 0.3 * exp(-abs(uv.x - path) * aspect() * 18.0);
    bolt *= 1.0 - smoothstep(0.55, 0.8, uv.y);
    vec4 s = streaks(uv, float(p_count), 45.0, 1.0 * u_scale, t_speed, tan(radians(p_angle)), p_color);
    c = c * (1.0 - s.a * 0.5) + s.rgb * 0.7;
    return c + p_flash * flash * (0.35 + bolt);
}
