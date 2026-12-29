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
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)); float r = length(d) / p_radius, a = atan(d.y, d.x);
    vec3 light = vec3(0.0); float cover = 0.0;
    float w = p_width * u_scale * 0.5 / (p_radius * u_res.y);
    for (int i = 0; i < p_rings; i++) {
        float n = float(i), rr = (n + 1.0) / float(p_rings), dir = mod(n, 2.0) * 2.0 - 1.0;
        float k = float(p_petals) * (mod(n, 3.0) == 2.0 ? 2.0 : 1.0);
        float x = a + t_spin * TAU * dir + n * 0.4;
        float shape = rr - (1.0 / float(p_rings)) * (0.75 * (1.0 - abs(sin(x * k * 0.5))));
        float line = abs(r - shape);
        line = min(line, abs(r - rr));
        vec2 c = vec2(cos(TAU / k * 0.5), sin(TAU / k * 0.5));
        float bead = abs(length(vec2(r - (rr - 0.5 / float(p_rings)), (mod(x, TAU / k) - TAU / k * 0.5) * r)) - 0.22 / float(p_rings));
        line = min(line, bead);
        float v = sat((w - line) / max(1.0 / (p_radius * u_res.y), 1e-5) + 0.5);
        float halo = exp(-line / (w * 5.0 + 0.003)) * 0.3 * p_glow;
        vec3 col = mix(p_color, p_color2, mod(n, 2.0));
        light = max(light, col * (v + halo)); cover = max(cover, v);
    }
    float inside = step(r, 1.04);
    return combine(uv, light * inside, cover * inside);
}
