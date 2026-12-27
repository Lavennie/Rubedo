vec3 effect(vec2 uv) {
    vec2 a = vec2(p_x1, p_y1), dir = normalize(rel(vec2(p_x2, p_y2), a) + vec2(1e-5, 0.0));
    float dist = abs(dot(rel(uv, a), vec2(-dir.y, dir.x)));
    return blur_disc(uv, p_radius * u_scale * smoothstep(p_width, p_width + p_falloff, dist));
}
