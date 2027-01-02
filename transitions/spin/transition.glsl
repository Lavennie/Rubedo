// the old picture spins away into the distance and the new one spins in
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y, side = p_direction == 0 ? -1.0 : 1.0;
    bool second = t >= 0.5;
    float k = second ? (1.0 - t) * 2.0 : t * 2.0;
    k = k * k;
    float size = max(1.0 - k, 0.001);
    float angle = side * (second ? -k : k) * p_turns * 3.14159265;
    vec2 p = rot(angle) * ((uv - 0.5) * vec2(asp, 1.0)) / size / vec2(asp, 1.0) + 0.5;
    return second ? to_in(p) : from_in(p);
}
