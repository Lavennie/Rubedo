vec3 effect(vec2 uv) {
    vec2 p = uv * vec2(aspect(), 1.0) * 9.0 / p_size;
    float n = fbm(p * 1.3);
    vec3 v = voronoi(p * 2.0 + n * 2.0, 0.0);
    float crystals = pow(sat(1.0 - (v.y - v.x) * 3.0), 3.0) * 0.6 + pow(fbm(p * 7.0 + v.x * 4.0), 2.0) * 0.9;
    float edge = u_has_field == 1 ? energy(uv, 0.0) : sat(length((uv - 0.5) * 2.0) - (1.35 - p_amount * 1.3) + (n - 0.5) * 0.9);
    float a = sat(edge * 1.6);
    vec3 c = src(uv + (vec2(noise(p * 6.0), noise(p * 6.0 + 9.0)) - 0.5) * 0.04 * p_refraction * a);
    return mix(c, p_color, sat(a * (0.25 + crystals)));
}
