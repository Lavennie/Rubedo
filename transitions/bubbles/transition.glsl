// bubbles rise with the new picture inside and swell until they fill the screen
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y, cell = asp / float(p_count);
    vec2 p = uv * vec2(asp, 1.0);
    vec2 base = floor(p / cell);
    float cover = 0.0, ring = 0.0, shine = 0.0;
    vec2 bend = vec2(0.0);
    for (int j = -4; j <= 4; j++) for (int i = -3; i <= 3; i++) {
        vec2 id = base + vec2(i, j), h = hash22(id + 21.0);
        float start = hash21(id + 8.0) * 0.4 + sat(1.0 - (id.y + 0.5) * cell) * 0.15;
        float k = sat((t - start) / (0.97 - start));
        if (k <= 0.0) continue;
        vec2 c = (id + 0.2 + 0.6 * h) * cell;
        c.y += cell * (1.0 - k) * 1.6;
        c.x += sin(k * 9.0 + h.y * 6.0) * cell * 0.15;
        float radius = cell * (0.18 * sat(k * 8.0) + 1.7 * k * k * k);
        vec2 d = (p - c) / radius;
        float q = length(d);
        if (q >= 1.0) continue;
        float inside = smoothstep(1.0, 0.94, q);
        if (inside >= cover) {
            float fade = 1.0 - smoothstep(0.5, 0.85, k);
            ring = pow(q, 5.0) * fade * inside;
            bend = -d * q * q * cell * 0.35 * fade;
            shine = sat(1.0 - length(d + vec2(0.4, 0.45)) * 4.0) * fade;
        }
        cover = max(cover, inside);
    }
    float done = smoothstep(0.9, 1.0, t);
    cover = mix(cover, 1.0, done);
    vec4 inner = to(uv + bend * (1.0 - done) / vec2(asp, 1.0));
    inner.rgb = mix(inner.rgb, vec3(0.85, 0.93, 1.0) * inner.a, ring * 0.65 * (1.0 - done)) + shine * 0.9 * inner.a * (1.0 - done);
    return mix(from(uv), inner, cover);
}
