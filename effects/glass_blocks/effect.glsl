vec3 effect(vec2 uv) {
    float s = max(4.0, p_size * u_scale); vec2 q = uv * u_res / s, f = fract(q) - 0.5;
    vec3 c = src(uv + f * dot(f, f) * 4.0 * p_refraction * s / u_res);
    float e = max(abs(f.x), abs(f.y));
    return c * (1.0 - p_edge * smoothstep(0.42, 0.5, e)) + p_edge * 0.3 * smoothstep(0.34, 0.42, e) * step(f.x + f.y, 0.0);
}
