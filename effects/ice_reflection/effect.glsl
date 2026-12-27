vec3 effect(vec2 uv) {
    vec2 p = uv * vec2(aspect(), 1.0) * 6.0 / p_facets;
    vec2 w = vec2(fbm(p * 1.4), fbm(p * 1.4 + 8.0)) - 0.5;
    vec3 v = voronoi(p + w * 0.9, 0.0);
    vec2 n = (vec2(hash11(v.z * 91.0), hash11(v.z * 37.0)) - 0.5) + w * 0.6;
    vec3 c = src(uv + n * 0.06 * p_refraction);
    c = mix(c, c * p_tint * 1.35 + p_tint * 0.12, p_tint_amount);
    float crack = sat(1.0 - (v.y - v.x) * 14.0), grain = fbm(p * 9.0);
    c = mix(c, vec3(0.93, 0.97, 1.0), p_frost * smoothstep(0.45, 0.85, grain) * 0.8);
    float light = pow(sat(sin((uv.x + uv.y) * 5.0 + n.x * 6.0 + t_glint * TAU)), 8.0);
    return c + (crack * 0.4 + light * 0.3 * (0.4 + hash11(v.z))) * p_shine;
}
