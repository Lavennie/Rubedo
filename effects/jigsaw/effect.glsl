// every piece has a place it belongs (home) and a place it is now; we look for the topmost piece over this pixel
vec3 effect(vec2 uv) {
    float cell = aspect() / float(p_pieces);
    vec2 n = vec2(float(p_pieces), max(1.0, floor(1.0 / cell + 0.5)));
    vec2 size = vec2(cell, 1.0 / n.y);                                   // pieces fill the picture exactly
    vec2 p = uv * vec2(aspect(), 1.0), off = vec2(float(p_seed) * 3.0);
    float k = sat((u_time - p_start) / p_duration);
    vec2 lifted = clamp(floor(vec2(p_center_x * aspect(), p_center_y) / size), vec2(0.0), n - 1.0);
    bool still = p_mode <= 1;
    vec3 col = p_back * (0.85 + 0.3 * fbm(p * vec2(3.0, 24.0)));
    if (p_mode == 1 || p_mode == 4) col = mix(col, tex(uv) * 0.18, 0.5);
    float best = -1.0, shadow = 0.0;
    vec2 own = clamp(floor(p / size), vec2(0.0), n - 1.0);
    for (int j = 0; j < int(n.y); j++) for (int i = 0; i < int(n.x); i++) {
        vec2 id = vec2(i, j);
        if (still && max(abs(id.x - own.x), abs(id.y - own.y)) > 1.0) continue;
        vec2 h = hash22(id + off + 2.0); float h2 = hash21(id + off + 11.0);
        vec2 home = (id + 0.5) * size, pos = home; float ang = 0.0, scale = 1.0, high = 0.0, order = h2 * 0.01;
        if (p_mode == 1) { if (h2 < p_missing) continue; }
        else if (p_mode == 2) {
            float a = sat((k * 1.25 - h.x) / 0.25); if (a <= 0.0) continue;
            a = 1.0 - pow(1.0 - a, 3.0); float side = h.y * TAU;
            pos = home + vec2(cos(side) * aspect(), sin(side)) * (1.0 - a) * 1.1; ang = (h2 - 0.5) * 3.0 * (1.0 - a); scale = 1.0 + 0.25 * (1.0 - a); high = 1.0 - a; order += high;
        } else if (p_mode == 3) {
            float a = max(0.0, k * 1.6 - h.x * 0.7 - (1.0 - home.y) * 0.25);
            pos = home + vec2((h.y - 0.5) * a * 0.5, a * a * 1.9); ang = (h2 - 0.5) * 6.0 * a; high = sat(a * 3.0); order += high;
        } else if (p_mode == 4 && id == lifted) {
            float a = sat((u_time - p_start) / 0.6); a = a * a * (3.0 - 2.0 * a);
            pos = home + vec2(size.x * 0.45, -size.y * 0.35) * a + vec2(0.0, sin(u_time * 2.0) * 0.006); ang = 0.2 * a; scale = 1.0 + 0.3 * a; high = a; order = 2.0;
        } else if (p_mode == 5) {
            if (h2 < p_missing * 2.0) { float a = smoothstep(0.0, 1.0, k); pos = mix(home, clamp(home + (h - 0.5) * 0.7, size * 0.5, vec2(aspect(), 1.0) - size * 0.5), a); ang = (h.x - 0.5) * 4.0 * a; high = a * 0.6; order += high; }
        } else if (p_mode == 6) {
            float m = step(h2, p_missing * 1.5);
            pos = home + m * vec2(sin(u_time * (0.5 + h.x) + h.y * 20.0), cos(u_time * (0.4 + h.y) + h.x * 20.0)) * size * 0.28; ang = m * sin(u_time * 0.7 + h.x * 9.0) * 0.25; high = m * 0.6; order += high;
        }
        vec2 d = p - pos;
        float reach = max(size.x, size.y) * 1.5 * scale;
        if (dot(d, d) > reach * reach) continue;
        vec2 q = home + rot(-ang) * d / scale;                      // the spot of the piece that lands here
        vec3 cut = jigsaw(q / size, n);
        bool inside = q.x >= 0.0 && q.y >= 0.0 && q.x <= aspect() && q.y <= 1.0 && cut.xy == id;
        if (high > 0.01) {                                          // a lifted piece casts a shadow
            vec2 qs = home + rot(-ang) * (d - vec2(0.018, 0.025) * high) / scale;
            if (qs.x >= 0.0 && qs.y >= 0.0 && qs.x <= aspect() && qs.y <= 1.0 && jigsaw(qs / size, n).xy == id) shadow = max(shadow, high);
        }
        if (!inside || order <= best) continue;
        best = order;
        float e = cut.z * min(size.x, size.y) * u_res.y;            // distance to the cut in picture pixels
        float bevel = max(2.0, min(size.x, size.y) * u_res.y * 0.07);
        vec3 pc = tex(q / vec2(aspect(), 1.0));
        float lit = 0.0;
        if (e < bevel) {
            vec2 s = vec2(bevel * 0.5 / u_res.y) / size;
            vec3 up = jigsaw(q / size - s, n);                      // toward the light: is the edge there?
            lit = (up.xy != id || up.z * min(size.x, size.y) * u_res.y < cut.z * min(size.x, size.y) * u_res.y) ? 1.0 : -1.0;
        }
        pc *= 1.0 + lit * 0.3 * p_depth * (1.0 - e / bevel);
        pc *= 1.0 - 0.6 * sat(1.6 - e) * step(0.001, p_depth);
        col = mix(col * (1.0 - 0.45 * shadow), pc, sat(e + (high > 0.01 || p_mode != 0 ? 0.3 : 1.0)));
        if (p_mode == 0) col = pc;
    }
    if (best < 0.5) col *= 1.0 - 0.45 * shadow * (best < 0.0 ? 1.0 : 0.6);
    return col;
}
