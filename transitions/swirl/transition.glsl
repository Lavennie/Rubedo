vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y, power = 1.0 - abs(t * 2.0 - 1.0);
    vec2 p = (uv - 0.5) * vec2(asp, 1.0);
    float k = sat(1.0 - length(p) / 0.8);
    p = rot(p_turns * TAU * power * k * k) * p;
    vec2 q = p / vec2(asp, 1.0) + 0.5;
    return mix(from(q), to(q), smoothstep(0.35, 0.65, t));
}
