vec4 transition(vec2 uv, float t) {
    vec2 asp = vec2(u_res.x / u_res.y, 1.0);
    vec3 v = voronoi(uv * asp * p_pieces, 0.0);
    float delay = v.z * 0.5, k = sat((t - delay) / 0.5);
    vec2 dir = vec2(hash11(v.z * 91.0) - 0.5, 0.4 + hash11(v.z * 17.0));
    vec2 p = uv - dir * k * k * 0.5;
    vec4 piece = from(p) * (1.0 - smoothstep(0.6, 1.0, k));
    float crack = step(v.y - v.x, 0.04) * step(0.001, k);
    piece.rgb *= 1.0 - 0.6 * crack;
    return piece + to(uv) * (1.0 - piece.a);
}
