vec3 effect(vec2 uv) {
    vec2 p = rot(radians(-p_tilt)) * rel(uv, vec2(0.5)) / p_zoom;
    vec2 half_ = vec2(aspect(), 1.0) * 0.5;
    float px = 1.0 / (u_res.y * p_zoom);
    vec2 e = half_ - abs(p);
    float inside = sat(min(e.x, e.y) / px + 0.5);
    vec2 sh = half_ - abs(p - vec2(0.02, 0.03));
    vec3 back = p_back * (1.0 - 0.45 * smoothstep(-0.05, 0.03, min(sh.x, sh.y)));
    float b = p_border;
    vec2 lo = -half_ + vec2(b), hi = half_ - vec2(b, b * 3.0);
    vec2 m = min(p - lo, hi - p);
    vec2 q = (p - lo) / (hi - lo);
    vec3 photo = tex(q);
    photo = mix(photo, photo * vec3(1.05, 0.98, 0.86) * 0.86 + vec3(0.11, 0.09, 0.12), p_fade);
    vec3 card = mix(p_paper * (0.97 + 0.03 * noise(p * 300.0)), photo, sat(min(m.x, m.y) / px + 0.5));
    return mix(back, card, inside);
}
