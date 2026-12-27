vec3 bow(float x) { return hsv2rgb(vec3(0.78 * (1.0 - x), 0.85, 1.0)) * smoothstep(0.0, 0.2, x) * (1.0 - smoothstep(0.8, 1.0, x)); }
vec3 effect(vec2 uv) {
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)); float r = length(d);
    float x = (r - p_radius) / p_width + 0.5;
    vec3 light = x > 0.0 && x < 1.0 ? bow(x) : vec3(0.0);
    float x2 = (r - p_radius * 1.3) / p_width + 0.5;
    if (p_double == 1 && x2 > 0.0 && x2 < 1.0) light += bow(1.0 - x2) * 0.45;
    float ends = 1.0 - p_fade * smoothstep(-0.4, 0.05, d.y / p_radius);
    return screen(tex(uv), light * p_opacity * ends * step(d.y, 0.0));
}
