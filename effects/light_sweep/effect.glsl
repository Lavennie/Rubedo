vec3 effect(vec2 uv) {
    float a = radians(p_angle), pos = dot(uv - 0.5, vec2(cos(a), sin(a)));
    float centre = fract(t_speed + 0.2) * 2.0 - 1.0, x = (pos - centre) / p_width;
    return tex(uv) + p_color * exp(-x * x) * p_intensity;
}
