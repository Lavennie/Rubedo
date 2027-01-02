// the new picture winds in along a spiral
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y;
    vec2 p = (uv - 0.5) * vec2(asp, 1.0);
    float r = length(p) / length(vec2(asp, 1.0) * 0.5);
    float a = fract(atan(p.y, p.x) / 6.2831853 + 0.5);
    float x = (floor(r * p_turns - a) + 1.0 + a) / (p_turns + 1.0);
    float m = sat((t * (1.0 + p_softness) - x) / p_softness);
    if (t <= 0.001) m = 0.0;
    if (t >= 0.999) m = 1.0;
    return mix(from(uv), to(uv), m);
}
