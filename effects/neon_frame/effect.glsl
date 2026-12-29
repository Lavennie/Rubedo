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
    vec2 q = rot(radians(-p_angle)) * rel(uv, vec2(p_center_x, p_center_y)); float R = p_radius, d;
    if (p_shape == 0) d = length(q) - R;
    else if (p_shape == 1) d = max(abs(q.x), abs(q.y)) - R;
    else if (p_shape == 2) d = poly(q, 3, R * 0.6);
    else if (p_shape == 3) d = sd_heart(q / R) * R;
    else if (p_shape == 4) d = poly(q, 5, R * 0.5) - R * 0.45 * pow(abs(cos(atan(q.x, -q.y) * 2.5)), 5.0);
    else if (p_shape == 5) d = poly(q, 6, R);
    else if (p_shape >= 7) { int ks[10] = int[](0, 4, 5, 7, 8, 9, 13, 14, 11, 12); d = shape_sd(ks[p_shape - 7], q / R) * R; }
    else { vec2 half_ = vec2(aspect(), 1.0) * 0.5 - 0.05; vec2 e = abs(rel(uv, vec2(0.5))) - half_ + 0.05; d = length(max(e, 0.0)) + min(max(e.x, e.y), 0.0) - 0.05; q = rel(uv, vec2(0.5)); }
    d = abs(d) * u_res.y; float w = p_width * u_scale * 0.5;
    float run = pow(0.5 + 0.5 * sin(atan(q.y, q.x) * 3.0 - t_chase * TAU), 8.0) * step(0.0001, abs(t_chase));
    vec3 base = p_color;
    if (t_cycle > 0.0) { vec3 h = rgb2hsv(base); base = hsv2rgb(vec3(fract(h.x + t_cycle), h.y, h.z)); }
    vec3 col = mix(base, p_color2, run);
    float on = 1.0 - p_flicker * step(0.82, hash11(floor(u_time * 17.0))) * 0.8;
    float core = sat(w - d + 0.5);
    float g = (exp(-d / (w * 2.5 + 2.0)) * 0.6 + exp(-d / (w * 10.0 + 8.0)) * 0.35) * p_glow * (1.0 + run * 0.6);
    vec3 light = (col * (core + g) + vec3(1.0) * sat(w * 0.5 - d + 0.5) * 0.85) * on;
    return combine(uv, light, core * on);
}
