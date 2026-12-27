vec4 transition(vec2 uv, float t) {
    float x = fract((p_direction == 0 ? uv.x : uv.y) * float(p_count));
    return x < t ? to(uv) : from(uv);
}
