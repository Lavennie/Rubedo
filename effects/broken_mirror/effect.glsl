vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c);
    float s = sqrt(float(p_pieces)) * 1.3;
    vec3 v = voronoi(d * s + 7.0, 0.0);
    float h = hash11(v.z * 57.0 + 0.3), h2 = hash11(v.z * 91.0 + 0.7);
    float ang = radians((h - 0.5) * 2.0 * p_tilt + sin(t_speed * TAU + h2 * 9.0) * 3.0 * step(0.0001, t_speed));
    vec2 q = unrel(rot(ang) * d, c) + (vec2(h, h2) - 0.5) * p_offset * 0.25;
    vec3 col = src(q) * (0.82 + 0.36 * h2);
    float line = sat(1.0 - (v.y - v.x) / s * u_res.y / (2.5 * u_scale + 0.5));
    return mix(col, vec3(0.92, 0.96, 1.0), line * p_edge) * (1.0 - 0.4 * p_edge * sat(1.0 - abs((v.y - v.x) / s * u_res.y - 5.0 * u_scale) / (3.0 * u_scale + 0.5)));
}
