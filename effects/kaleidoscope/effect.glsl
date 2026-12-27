vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y) * u_res, d = uv * u_res - c;
    float r = length(d) / p_zoom, s = TAU / float(p_slices), a = mod(atan(d.y, d.x), s);
    a = min(a, s - a) + radians(t_spin);
    return src((c + r * vec2(cos(a), sin(a))) / u_res);
}
