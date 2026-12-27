vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c);
    float a = radians(p_angle) * smoothstep(p_radius * 0.5, p_radius + 0.02, length(d)), j = hash21(uv * u_res);
    vec3 sum = vec3(0.0);
    for (int i = 0; i < 40; i++) sum += src(unrel(rot(a * ((float(i) + j) / 40.0 - 0.5)) * d, c));
    return sum / 40.0;
}
