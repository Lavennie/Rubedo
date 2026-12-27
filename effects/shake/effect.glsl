float n(float t, float k) { return sin(t * k) + 0.5 * sin(t * k * 2.3 + k); }
vec3 effect(vec2 uv) {
    vec2 p = (uv - 0.5) * u_res - p_amount * u_scale * vec2(n(t_speed, 2.9), n(t_speed, 3.7)) / 1.5;
    return src(rot(radians(p_rotate * n(t_speed, 1.7) / 1.5)) * p / 1.04 / u_res + 0.5);
}
