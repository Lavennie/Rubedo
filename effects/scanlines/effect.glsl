vec3 effect(vec2 uv) {
    vec2 n = uv * 2.0 - 1.0; float bend = 1.0 + p_curve * dot(n, n);
    vec2 q = (n * bend + 1.0) * 0.5;
    vec2 e = min(q, 1.0 - q) * u_res;
    float spacing = max(2.0, p_spacing * u_scale);
    float wave = 0.5 + 0.5 * cos(TAU * (uv.y * u_res.y / spacing + t_roll));
    return tex(q) * (1.0 - p_darkness * wave) * sat(min(e.x, e.y) + 0.5);
}
