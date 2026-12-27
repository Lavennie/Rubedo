vec3 effect(vec2 uv) {
    vec3 col = tex(uv) * (1.0 - p_darken); vec2 p = uv * vec2(aspect(), 1.0);
    for (int s = 0; s < p_count; s++) {
        float tt = t_rate * 0.6 + float(s) / float(p_count), k = fract(tt), id = floor(tt) * 8.0 + float(s);
        vec2 c = vec2((0.1 + 0.8 * hash11(id)) * aspect(), 0.08 + p_height * hash11(id + 3.0));
        vec3 hue = mix(p_color, hsv2rgb(vec3(hash11(id + 7.0), 0.8, 1.0)), p_rainbow);
        if (k < 0.2) {
            float u = k / 0.2; vec2 r = vec2(c.x, mix(1.05, c.y, 1.0 - (1.0 - u) * (1.0 - u)));
            vec2 q = p - r; q.y = q.y - clamp(q.y, 0.0, 0.06);
            col += hue * exp(-length(q) * 500.0) * 1.4;
            continue;
        }
        float e = (k - 0.2) / 0.8, grow = 1.0 - pow(1.0 - e, 3.0);
        if (length(p - c) > p_size * 1.5 + 0.15) continue;
        for (int i = 0; i < p_sparks; i++) {
            vec2 h = hash22(vec2(float(i), id)); float an = h.x * TAU, sp = sqrt(h.y) * p_size;
            vec2 pos = c + vec2(cos(an), sin(an)) * sp * grow + vec2(0.0, e * e * 0.12);
            float d = length(p - pos);
            float blink = 0.6 + 0.4 * sin(u_time * 25.0 + h.y * 40.0);
            col += hue * (exp(-d * u_res.y / (2.6 * u_scale + 0.7)) * 1.5 + exp(-d * u_res.y / (10.0 * u_scale + 2.0)) * 0.2) * (1.0 - e * e) * blink;
        }
        col += hue * exp(-length(p - c) * 9.0) * exp(-e * 12.0);
    }
    return col;
}
