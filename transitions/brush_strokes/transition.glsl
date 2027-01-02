// the new picture is painted over the old one, stroke by stroke, back and forth
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y;
    vec2 p = rot(radians(p_angle)) * ((uv - 0.5) * vec2(asp, 1.0));
    float tall = abs(sin(radians(p_angle))) * asp + abs(cos(radians(p_angle)));
    float wide = abs(cos(radians(p_angle))) * asp + abs(sin(radians(p_angle)));
    float n = float(p_strokes), band = tall / n;
    float y = p.y + tall * 0.5, x = p.x / wide + 0.5;
    float cover = 0.0, thick = 0.0;
    for (int i = 0; i < p_strokes; i++) {
        float mid = (float(i) + 0.5) * band + (noise(vec2(x * 3.0, float(i) * 7.0)) - 0.5) * band * 0.35;
        float across = (y - mid) / (band * 0.82);
        if (abs(across) > 1.2) continue;
        float start = float(i) / n * 0.62, k = sat((t - start) / 0.36);
        if (k <= 0.0) continue;
        float along = i % 2 == 0 ? x : 1.0 - x;
        float hair = noise(vec2(across * 23.0, float(i) * 13.0));
        float fine = noise(vec2(across * 61.0, along * 5.0 + float(i)));
        float head = k * 1.45 - 0.12 - p_bristles * 0.22 * hair - 0.5 * across * across * 0.12;
        float m = smoothstep(0.02, -0.02, along - head);
        float edge = 1.0 - smoothstep(0.75, 1.15, abs(across) + (hair - 0.5) * 0.5 * p_bristles);
        float dry = smoothstep(0.0, 0.35, head - along + 0.15 * fine);
        m *= edge * mix(1.0, sat(dry + step(0.42, fine + hair * 0.4)), p_bristles * (1.0 - smoothstep(0.7, 1.0, k)));
        if (m > cover) { cover = m; thick = (hair - 0.5) * (1.0 - smoothstep(0.75, 1.0, k)); }
    }
    float done = smoothstep(0.88, 1.0, t);
    cover = mix(cover, 1.0, done);
    vec4 paint = to(uv);
    paint.rgb *= 1.0 + thick * 0.45 * (1.0 - done);
    return mix(from(uv), paint, cover);
}
