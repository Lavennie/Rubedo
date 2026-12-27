vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c);
    float k = 1.0 - smoothstep(p_radius * 0.3, p_radius, length(d)), t = TAU * t_speed;
    vec2 s = 1.0 + p_amount * k * vec2(sin(t), -sin(t));
    return src(unrel(d * s + vec2(p_amount * k * 0.3 * sin(t * 1.7) * d.y * 3.0, 0.0), c));
}
