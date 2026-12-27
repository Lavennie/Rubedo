vec4 transition(vec2 uv, float t) {
    float b = max(1.0, u_res.x * p_block / 100.0);
    return hash21(floor(uv * u_res / b) + 7.0) < t ? to(uv) : from(uv);
}
