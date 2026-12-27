vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y;
    float d = length((uv - 0.5) * vec2(asp, 1.0)) / length(vec2(asp, 1.0) * 0.5);
    float soft = max(p_softness, 2.0 / u_res.y);
    float m = sat((t * (1.0 + soft) - d) / soft);
    if (t >= 0.999) m = 1.0;
    return mix(from(uv), to(uv), m);
}
