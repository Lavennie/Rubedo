vec3 effect(vec2 uv) {
    float a = radians(p_angle), len = p_length * u_scale;
    vec2 d = vec2(cos(a), -sin(a)) * len / u_res; vec3 sum = vec3(0.0);
    for (int i = 0; i < 48; i++) sum += src(uv + d * (float(i) / 47.0 - 0.5));
    return sum / 48.0;
}
