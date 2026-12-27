vec3 shifted(vec2 uv) {
    vec3 h = rgb2hsv(src(uv));
    h.x = fract(h.x + (p_hue + t_cycle) / 360.0); h.y = sat(h.y * p_saturation);
    return hsv2rgb(h);
}
vec3 effect(vec2 uv) {
    vec3 c = shifted(uv);
    if (p_split > 0.0) {
        vec2 o = vec2(cos(radians(p_angle)), sin(radians(p_angle))) * p_split * u_scale / u_res;
        c.r = shifted(uv - o).r; c.b = shifted(uv + o).b;
    }
    return c;
}
