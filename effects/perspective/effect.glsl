vec3 effect(vec2 uv) {
    float ay = radians(p_tilt_x + (t_sway != 0.0 ? 15.0 * sin(TAU * t_sway) : 0.0)), ax = radians(p_tilt_y);
    float cy = cos(ay), sy = sin(ay), cx = cos(ax), sx = sin(ax);
    mat3 R = mat3(cy, 0, -sy, sy * sx, cx, cy * sx, sy * cx, -sx, cy * cx);
    vec3 n = R[2], o = vec3(0, 0, -2.0), ray = vec3(rel(uv, vec2(0.5)) / p_zoom, 2.0);
    float t = dot(-o, n) / dot(ray, n);
    vec3 hit = o + ray * t;
    vec2 q = vec2(dot(hit, R[0]) / aspect(), dot(hit, R[1])) + 0.5;
    vec2 e = min(q, 1.0 - q) * u_res;
    return mix(p_color, tex(q), sat(min(e.x, e.y) + 0.5) * step(0.0, t));
}
