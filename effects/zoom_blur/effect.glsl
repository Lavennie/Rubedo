vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y); vec3 sum = vec3(0.0);
    float jitter = hash21(uv * u_res);
    for (int i = 0; i < 48; i++) sum += src(c + (uv - c) / (1.0 + p_amount * (float(i) + jitter) / 48.0));
    return sum / 48.0;
}
