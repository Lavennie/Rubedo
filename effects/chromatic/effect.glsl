vec3 effect(vec2 uv) {
    vec2 d = uv - vec2(p_center_x, p_center_y);
    vec2 o = d * mix(1.0, dot(d, d) * 4.0, p_falloff) * p_amount * u_scale * 4.0 / u_res.y;
    vec3 sum = vec3(0.0), weight = vec3(0.0);
    for (int i = 0; i < 16; i++) {
        float k = float(i) / 15.0;
        vec3 w = mix(vec3(step(k, 0.33), step(0.33, k) * step(k, 0.66), step(0.66, k)), sat(vec3(1.0 - k * 2.0, 1.0 - abs(k * 2.0 - 1.0), k * 2.0 - 1.0)), p_steps) + 1e-4;
        sum += src(uv + o * (k - 0.5) * 2.0) * w; weight += w;
    }
    return sum / weight;
}
