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
    vec2 p = rel(uv, vec2(p_center_x, p_center_y)) / p_radius;
    if (dot(p, p) > 4.0) return combine(uv, vec3(0.0), 0.0);
    float inner = 1.0 / float(p_k) + p_inner * 0.5, pen = p_pen * inner, scale = 1.0 / (abs(1.0 - inner) + pen);
    float best = 9.0, at = 0.0; float upto = t_speed > 0.0 ? fract(t_speed * 0.5) * 1.25 : 1.0; vec2 prev = vec2(0.0);
    for (int i = 0; i <= 420; i++) {
        float u = float(i) / 420.0; if (u > upto) break;
        float t = u * TAU * 5.0;
        float t2 = t * (1.0 - inner) / inner * floor(float(p_k) * 0.5 + 0.5) / 3.0;
        vec2 q = ((1.0 - inner) * vec2(cos(t), sin(t)) + pen * vec2(cos(t2), -sin(t2))) * scale;
        if (i > 0) { vec2 e = q - prev; float h = sat(dot(p - prev, e) / max(dot(e, e), 1e-6)); float d = length(p - prev - e * h); if (d < best) { best = d; at = u; } }
        prev = q;
    }
    float d = best * p_radius * u_res.y, w = p_width * u_scale * 0.5;
    float line = sat(w - d + 0.5), halo = exp(-d / (w * 4.0 + 1.0)) * 0.35 * p_glow;
    vec3 col = mix(p_color, hsv2rgb(vec3(fract(at * 2.0 + u_time * 0.05), 0.8, 1.0)), p_rainbow);
    return combine(uv, col * (line + halo), line);
}
