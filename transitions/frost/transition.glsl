// ice creeps in from the edges, then melts to the new picture
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y;
    vec2 p = uv * vec2(asp, 1.0) * 9.0 / p_crystals;
    vec3 v = voronoi(p, 0.0), fine = voronoi(p * 3.1 + 4.0, 0.0);
    float ridge = 1.0 - smoothstep(0.0, 0.14, v.y - v.x);
    float needle = 1.0 - smoothstep(0.0, 0.1, fine.y - fine.x);
    float amount = sin(3.14159265 * t);
    float from_edge = 1.0 - 2.0 * min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
    float grown = sat((amount * 1.9 - 1.25 + from_edge + (fbm(p * 0.4) - 0.5) * 0.8 - v.z * 0.15) * 2.5);
    grown = max(grown * sat(amount * 5.0), smoothstep(0.85, 1.0, amount));
    vec2 bend = (vec2(hash11(v.z * 31.0), hash11(v.z * 57.0)) - 0.5) * 0.05 * grown;
    vec4 scene = t < 0.5 ? from(uv + bend) : to(uv + bend);
    vec3 col = p_ice * (0.72 + 0.16 * v.z + 0.28 * ridge + 0.2 * needle);
    float solid = grown * mix(0.72, 1.0, smoothstep(0.8, 1.0, amount));
    return layer_over(vec4(col, 1.0) * solid, scene);
}
