vec3 effect(vec2 uv) {
    float t = t_speed * TAU, edge_ = p_amount * 0.45;
    int n = p_drips; int near = int(uv.x * float(n));
    for (int k = -1; k <= 1; k++) {
        int i = near + k; if (i < 0 || i >= n) continue;
        vec2 h = hash22(vec2(float(i), 9.0)), h2 = hash22(vec2(float(i), 31.0));
        float c = (float(i) + h.x) / float(n), width = 0.006 + 0.02 * h.y, len = h2.x;
        float stretch = 0.75 + 0.25 * sin(t + h2.y * 6.28);
        float u = (uv.x - c) / width;
        float tip = p_amount * (0.45 + len * stretch);
        float neck = tip - width * aspect() * (1.0 - sqrt(max(0.0, 1.0 - u * u)));
        float flare = 1.0 - smoothstep(0.8, 2.2, abs(u));
        if (abs(u) < 1.0) edge_ = max(edge_, neck);
        edge_ = max(edge_, p_amount * 0.45 + (tip - p_amount * 0.45) * 0.3 * flare * flare);
    }
    edge_ += 0.01 * sin(uv.x * 40.0 + t);
    float depth = (edge_ - uv.y) * u_res.y, alpha = sat(depth) * 0.93;
    vec3 base = p_color == 4 ? p_custom * 255.0 : p_color == 1 ? vec3(170,130,235) : p_color == 2 ? vec3(240,90,170) : p_color == 3 ? vec3(60,160,240) : vec3(90,205,40);
    float x = (depth - 10.0 * u_scale) / max(1.0, 5.0 * u_scale);
    vec3 slime = base / 255.0 * (0.75 + 0.25 * sat(depth / (u_res.y * 0.2))) + exp(-x * x) * 0.47 * p_shine;
    return mix(tex(uv), sat(slime), alpha);
}
