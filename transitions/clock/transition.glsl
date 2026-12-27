vec4 transition(vec2 uv, float t) {
    vec2 p = (uv - 0.5) * vec2(u_res.x / u_res.y, 1.0);
    float a = fract(atan(p.x, -p.y) / TAU);
    if (p_direction == 1) a = 1.0 - a;
    return a < t ? to(uv) : from(uv);
}
