vec3 effect(vec2 uv) {
    float t = fract(t_speed), up = 4.0 * t * (1.0 - t), hit = exp(-min(t, 1.0 - t) * 18.0);
    vec2 s = vec2(1.0 + p_squash * hit, 1.0 - p_squash * hit);
    vec2 p = uv - vec2(0.5, 1.0); p /= s; p.y += p_height * up;
    return src(p + vec2(0.5, 1.0));
}
