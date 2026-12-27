vec3 effect(vec2 uv) {
    float a = radians(p_angle);
    vec2 o = mix(vec2(cos(a), sin(a)), (uv - 0.5) * 2.0, p_radial) * p_depth * u_scale / u_res;
    vec3 l = src(uv - o), r = src(uv + o);
    if (p_style == 0) return vec3(l.r, r.g, r.b);
    if (p_style == 1) return vec3(r.r, l.g, r.b);
    return vec3(l.r, l.g, r.b);
}
