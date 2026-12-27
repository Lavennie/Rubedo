vec4 transition(vec2 uv, float t) {
    t = t * t * (3.0 - 2.0 * t);
    vec2 d = p_direction == 0 ? vec2(1, 0) : p_direction == 1 ? vec2(-1, 0) : p_direction == 2 ? vec2(0, 1) : vec2(0, -1);
    vec2 p = uv + d * t;
    if (p.x >= 0.0 && p.x <= 1.0 && p.y >= 0.0 && p.y <= 1.0) return from(p);
    return to(fract(p));
}
