vec3 effect(vec2 uv) {
    float t = t_speed * TAU;
    vec2 p = (uv - 0.5) * u_res - p_amount * u_scale * vec2(sin(t * 0.5) * 0.6, sin(t));
    return src(rot(radians(p_tilt * sin(t * 0.7))) * p / p_zoom / u_res + 0.5);
}
