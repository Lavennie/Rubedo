vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c) / p_radius;
    float r = length(d), px = 1.5 / (p_radius * u_res.y);
    if (r > 1.0 + px) return tex(uv);
    float z = sqrt(max(0.0, 1.0 - r * r));
    vec3 col = src(unrel(d * p_radius * mix(1.0, z * 0.8 + 0.35, p_refraction), c));
    col *= 0.75 + 0.25 * z;
    float hl = pow(sat(1.0 - length(d - vec2(-0.4, -0.45))), 4.0) + 0.3 * pow(sat(r), 6.0);
    return mix(col + hl * p_shine, tex(uv), sat((r - 1.0) / px + 0.5));
}
