vec3 effect(vec2 uv) {
    float r = p_radius * u_scale; if (r < 0.5) return tex(uv);
    vec2 d = (u_pass == 0 ? vec2(1, 0) : vec2(0, 1)) / u_res; vec3 sum = vec3(0.0);
    for (int i = 0; i < 41; i++) sum += tex(uv + d * r * (float(i) / 20.0 - 1.0));
    return sum / 41.0;
}
