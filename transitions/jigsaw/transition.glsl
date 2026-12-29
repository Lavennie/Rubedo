// the new picture is put together piece by piece over the old one
vec4 transition(vec2 uv, float progress) {
    float asp = u_res.x / u_res.y, cell = asp / float(p_pieces);
    vec2 n = vec2(float(p_pieces), max(1.0, floor(1.0 / cell + 0.5))), size = vec2(cell, 1.0 / n.y), p = uv * vec2(asp, 1.0);
    vec4 col = from(uv); float best = -1.0;
    for (int j = 0; j < int(n.y); j++) for (int i = 0; i < int(n.x); i++) {
        vec2 id = vec2(i, j), h = hash22(id + 2.0);
        float a = clamp((progress * 1.3 - h.x) / 0.3, 0.0, 1.0); if (a <= 0.0) continue;
        a = 1.0 - pow(1.0 - a, 3.0);
        vec2 home = (id + 0.5) * size, pos = home + vec2(cos(h.y * TAU) * asp, sin(h.y * TAU)) * (1.0 - a) * 1.1, d = p - pos;
        float scale = 1.0 + 0.25 * (1.0 - a), reach = max(size.x, size.y) * 1.5 * scale;
        if (dot(d, d) > reach * reach) continue;
        vec2 q = home + rot(-(h.x - 0.5) * 3.0 * (1.0 - a)) * d / scale;
        if (q.x < 0.0 || q.y < 0.0 || q.x > asp || q.y > 1.0) continue;
        vec3 cut = jigsaw(q / size, n); if (cut.xy != id) continue;
        float order = 1.0 - a + h.y * 0.001; if (order <= best) continue;
        best = order;
        float e = cut.z * min(size.x, size.y) * u_res.y;
        col = to(q / vec2(asp, 1.0));
        col.rgb *= 1.0 - 0.45 * clamp(2.0 - e, 0.0, 1.0) * (1.0 - smoothstep(0.85, 1.0, progress));
    }
    return col;
}
