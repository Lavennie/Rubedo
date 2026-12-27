vec3 effect(vec2 uv) {
    vec2 q = uv * float(p_count); q.x += t_slide * mod(floor(q.y), 2.0) * 2.0 - t_slide;
    vec2 f = fract(q);
    if (p_mirror_ == 1) f = mirrored(q);
    vec2 g = step(vec2(p_gap * 0.5), fract(q)) * step(fract(q), vec2(1.0 - p_gap * 0.5));
    return mix(p_color, tex(f), g.x * g.y);
}
