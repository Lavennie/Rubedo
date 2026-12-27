vec4 transition(vec2 uv, float t) {
    vec2 p = rot(radians(p_angle)) * (uv - 0.5) + 0.5;
    float r = p_direction == 0 ? p.x : p_direction == 1 ? 1.0 - p.x : p_direction == 2 ? p.y : 1.0 - p.y;
    float soft = max(p_softness, 0.001);
    float m = sat((t * (1.0 + soft) - r) / soft);
    if (t <= 0.001) m = 0.0; if (t >= 0.999) m = 1.0;
    return mix(from(uv), to(uv), m);
}
