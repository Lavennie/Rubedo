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

float poly(vec2 p, int n, float r) { float a = atan(p.x, -p.y), k = TAU / float(n); return cos(floor(0.5 + a / k) * k - a) * length(p) - r; }
vec3 effect(vec2 uv) {
    vec3 light = vec3(0.0); float cover = 0.0;
    vec2 p = uv * vec2(aspect(), 1.0); float a = radians(p_angle);
    for (int i = 0; i < p_count; i++) {
        vec2 h = hash22(vec2(float(i), 5.0)); float h2 = hash21(vec2(float(i), 11.0));
        float r = p_size * u_scale / u_res.y * (0.4 + h2);
        vec2 span = vec2(aspect(), 1.0) + r * 4.0;
        vec2 pos = mod(h * span + vec2(cos(a), sin(a)) * t_speed * (0.5 + h2), span) - r * 2.0;
        vec2 q = p - pos;
        if (dot(q, q) > r * r * 9.0) continue;
        q = rot(t_spin * TAU * (h.x - 0.5) * 2.0 + h.y * TAU) * q;
        int s = p_shape == 0 ? 1 + int(h.x * 6.999) : p_shape;
        float d = s == 1 ? length(q) - r * 0.85 : s == 2 ? max(abs(q.x), abs(q.y)) - r * 0.72 : s == 3 ? poly(q, 3, r * 0.55) : s == 4 ? poly(q, 6, r * 0.78)
                : s == 5 ? poly(q, 5, r * 0.42) - r * 0.4 * pow(abs(cos(atan(q.x, -q.y) * 2.5)), 8.0) : s == 6 ? max(min(abs(q.x), abs(q.y)) - r * 0.2, max(abs(q.x), abs(q.y)) - r * 0.85) : abs(length(q) - r * 0.7) - r * 0.14;
        if (s >= 8) { int ks[7] = int[](0, 4, 5, 8, 11, 12, 14); d = (s == 15 ? sd_heart(q / r) : shape_sd(ks[min(s - 8, 6)], q / r)) * r; }
        d *= u_res.y;
        float w = p_outline * u_scale;
        float fill = p_outline <= 0.0 ? sat(0.5 - d) : sat(w * 0.5 - abs(d) + 0.5);
        vec3 col = mix(mix(p_color, p_color2, step(0.5, h2)), hsv2rgb(vec3(h.y, 0.75, 1.0)), p_rainbow);
        float halo = exp(-max(0.0, abs(d) - w * 0.5) / (6.0 * u_scale + r * u_res.y * 0.08)) * 0.3 * p_glow;
        light = light * (1.0 - fill * 0.85) + col * (fill + halo * (1.0 - fill));
        cover = max(cover, fill);
    }
    return combine(uv, light, cover);
}
