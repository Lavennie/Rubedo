vec4 transition(vec2 uv, float t) {
    float n = fbm(uv * vec2(u_res.x / u_res.y, 1.0) * p_scale);
    n = sat((n - 0.2) / 0.6);
    float k = t * 1.3 - 0.15;
    vec4 c = n < k ? to(uv) : from(uv);
    float edge = sat(1.0 - abs(n - k) / 0.08) * step(0.001, t) * step(t, 0.999);
    vec3 fire = mix(p_tint, vec3(1.0, 0.95, 0.7), pow(edge, 3.0));
    return mix(c, vec4(fire, 1.0), edge);
}
