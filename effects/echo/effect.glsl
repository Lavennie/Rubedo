vec3 effect(vec2 uv) {
    vec3 c = tex(uv), o = c; float a = radians(p_angle);
    for (int i = 1; i <= p_copies; i++) {
        float n = float(i), k = pow(1.0 - p_fade * 0.5, n) * 0.6;
        vec2 q = (uv - 0.5) / (1.0 + p_zoom * n) + 0.5 - vec2(cos(a), -sin(a)) * n * p_distance * u_scale / u_res;
        o = mix(o, max(o, src(q) * mix(vec3(1.0), p_tint, n / float(p_copies))), k);
    }
    return o;
}
