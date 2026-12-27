vec3 effect(vec2 uv) {
    float f = fract(t_rate);
    float on = t_rate > 0.0 ? step(f, p_hold) : 1.0;
    float k = (t_rate > 0.0 ? 1.0 - sat(f / max(p_hold, 0.001)) : 1.0);
    float punch = t_rate > 0.0 ? exp(-f * 8.0) : 1.0;
    vec2 c = vec2(p_center_x, p_center_y);
    vec2 q = c + (uv - c) / (1.0 + p_zoom * punch);
    vec3 base = src(q);
    vec2 o = (uv - c) * p_split * u_scale * 2.0 / u_res.x * punch;
    base.r = src(q + o).r; base.b = src(q - o).b;
    if (on < 0.5) return base;
    float flip = step(0.5, fract(floor(f * 30.0) * 0.5));
    float l = luma(base);
    vec3 e = vec3(l);
    if (p_style == 0) e = vec3(abs(flip - smoothstep(0.42, 0.52, l)));
    else if (p_style == 1) e = 1.0 - base;
    else if (p_style == 2) e = mix(vec3(0.02), p_color, smoothstep(0.3, 0.7, l)) + vec3(smoothstep(0.75, 0.9, l));
    else if (p_style == 3) e = mix(base, p_color, 0.75 * k) + p_color * 0.3;
    else { vec2 px = vec2(2.0) / u_res; float g = abs(luma(src(q + vec2(px.x, 0.0))) - luma(src(q - vec2(px.x, 0.0)))) + abs(luma(src(q + vec2(0.0, px.y))) - luma(src(q - vec2(0.0, px.y)))); e = vec3(1.0 - sat(g * 4.0)); }
    vec2 d = rel(uv, c); float r = length(d), a = atan(d.y, d.x) / TAU;
    float id = floor(a * 180.0), w = 1.0 - abs(fract(a * 180.0) * 2.0 - 1.0);
    float burst = step(0.55, hash21(vec2(id, floor(u_time * 24.0)))) * sat((r - 0.18 - 0.35 * hash11(id)) * 3.0) * w;
    e = mix(e, vec3(p_style == 0 ? flip : 1.0), sat(burst * 2.5) * p_lines);
    return mix(base, e, p_strength_fx);
}
