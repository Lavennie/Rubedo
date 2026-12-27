vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y, power = 1.0 - abs(t * 2.0 - 1.0);
    vec2 p = (uv - 0.5) * vec2(asp, 1.0);
    float r = length(p);
    vec2 o = p / max(r, 0.001) * sin(r * p_waves * TAU - t * 20.0) * p_amplitude * power;
    o.x /= asp;
    return mix(from(uv + o), to(uv + o), smoothstep(0.2, 0.8, t));
}
