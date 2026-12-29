vec3 combine(vec2 uv, vec3 light, float cover) {
    vec3 c = tex(uv) * (1.0 - p_darken);
    light *= p_opacity; cover = sat(cover) * p_opacity;
    if (p_blend == 4) return c * sat(vec3(1.0 - cover) + light);                                   // tint
    if (p_blend == 5) return mix(c, overlay(c, sat(light / max(cover, 0.05))), cover);
    if (p_blend == 6) return abs(c - sat(light));
    if (p_blend == 7) return c + light * smoothstep(0.3, 0.75, luma(tex(uv)));
    if (p_blend == 0) return screen(c, light);
    if (p_blend == 1) return c + light;
    if (p_blend == 2) return c * (1.0 - cover) + light;
    return c + light * (1.0 - smoothstep(0.15, 0.6, luma(tex(uv))));
}

vec3 effect(vec2 uv) {
    vec3 light = vec3(0.0); if (p_count == 0) return combine(uv, light, 0.0);
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)); float r = length(d), a = atan(d.y, d.x);
    float per = float(p_count) / 4.0;
    for (int l = 0; l < 4; l++) {
        if (p_speed == 0.0 && t_speed == 0.0) {
            float cell = sqrt(aspect() / per); vec2 q = uv * vec2(aspect(), 1.0) / cell + float(l) * 13.7, id = floor(q);
            vec2 h = hash22(id); vec2 o = (fract(q) - 0.15 - 0.7 * h) * cell * u_res.y;
            float b = 1.0 - p_twinkle * (0.5 + 0.5 * sin(u_time * (2.0 + 4.0 * h.x) + h.y * 30.0));
            float s = max(0.6, p_size * u_scale * (0.3 + 0.7 * hash21(id + 4.0)));
            light += mix(p_color, hsv2rgb(vec3(h.x, 0.5, 1.0)), p_rainbow) * exp(-dot(o, o) / (s * s)) * b;
        } else {
            float depth = fract(float(l) / 4.0 + t_speed), z = 1.0 - depth;
            vec2 q = d * (z * 2.5 + 0.12);
            float cell = sqrt(3.0 / per); vec2 g = q / cell + float(l) * 29.0, id = floor(g);
            vec2 h = hash22(id), o = fract(g) - 0.15 - 0.7 * h;
            vec2 radial = d / max(r, 1e-3);
            float along = dot(o, radial), across = dot(o, vec2(-radial.y, radial.x));
            o = radial * along / (1.0 + p_streak * 8.0 * sat(r * 2.0)) + vec2(-radial.y, radial.x) * across;
            float px = max(0.6, p_size * u_scale * (0.4 + depth)) / u_res.y * (z * 2.5 + 0.12) / cell;
            float b = smoothstep(0.0, 0.25, depth) * smoothstep(1.0, 0.85, depth);
            light += mix(p_color, hsv2rgb(vec3(h.x, 0.5, 1.0)), p_rainbow) * exp(-dot(o, o) / (px * px)) * b;
        }
    }
    return combine(uv, light, luma(light));
}
