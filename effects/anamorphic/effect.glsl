vec3 effect(vec2 uv) {
    if (u_pass == 0) return sat((tex(uv) - p_threshold) * 3.0);
    float len = p_length * u_scale * (u_pass == 1 ? 1.0 : 0.12); vec3 sum = vec3(0.0); float total = 0.0;
    for (int i = -24; i <= 24; i++) { float w = exp(-abs(float(i)) / 9.0); sum += tex(uv + vec2(float(i) / 24.0 * len / u_res.x, 0.0)) * w; total += w; }
    sum /= total;
    return u_pass == 1 ? sum : orig(uv) + sum * p_color * p_intensity;
}
