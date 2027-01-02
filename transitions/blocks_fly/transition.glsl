// the old picture breaks into squares that spin away towards the viewer
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y, cell = asp / float(p_tiles);
    vec2 p = uv * vec2(asp, 1.0);
    vec2 nx = vec2(float(p_tiles), ceil(1.0 / cell));
    vec4 col = to(uv);
    float best = -1.0;
    vec4 top = vec4(0.0);
    for (int j = 0; j < int(nx.y); j++) for (int i = 0; i < int(nx.x); i++) {
        vec2 id = vec2(i, j), h = hash22(id + 9.0);
        vec2 home = (id + 0.5) * cell;
        float start = sat(1.0 - home.y) * 0.25 + h.x * 0.25;
        float k = sat((t - start) / (1.0 - start));
        vec2 away = (home - vec2(asp, 1.0) * 0.5);
        vec2 pos = home + (away * 1.6 + vec2(h.y - 0.5, 0.35)) * k * k;
        float size = 1.0 + k * k * 1.4;
        vec2 d = p - pos;
        if (abs(d.x) > cell * size && abs(d.y) > cell * size) continue;
        vec2 l = rot((h.y - 0.5) * 7.0 * k * k) * d / size;
        if (abs(l.x) > cell * 0.5 + 1e-5 || abs(l.y) > cell * 0.5 + 1e-5) continue;
        float fade = 1.0 - smoothstep(0.65, 1.0, k);
        float order = k + h.x * 0.001;
        if (order <= best || fade <= 0.0) continue;
        best = order;
        top = from_in((home + l) / vec2(asp, 1.0)) * fade;
    }
    return layer_over(top, col);
}
