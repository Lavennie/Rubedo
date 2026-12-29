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

float seg_grid(vec2 p, float a, float s) { float x = dot(p, vec2(cos(a), sin(a))); return abs(mod(x, s) - s * 0.5); }
vec3 effect(vec2 uv) {
    float s = max(8.0, p_size * u_scale), a = radians(p_angle);
    vec2 p = rot(a) * (uv * u_res) + vec2(t_speed * s);
    float d = 1e6, node = 1e6;
    if (p_kind == 0) { d = min(seg_grid(p, 0.0, s), seg_grid(p, PI * 0.5, s)); node = length(mod(p, s) - s * 0.5); }
    else if (p_kind == 1) { float h = s * 0.866; d = min(min(seg_grid(p, PI * 0.5, h), seg_grid(p + vec2(0.0, 0.0), PI / 6.0, h)), seg_grid(p, -PI / 6.0, h)); }
    else if (p_kind == 2 || p_kind == 4) {
        vec2 h = vec2(s, s * 1.73205), m = mod(p, h) - h * 0.5, n = mod(p - h * 0.5, h) - h * 0.5;
        vec2 g = dot(m, m) < dot(n, n) ? m : n; vec2 q = abs(g);
        d = s * 0.5 - max(q.x, q.x * 0.5 + q.y * 0.866);
        node = length(vec2(q.x, q.y - s * 0.577));
        node = min(node, length(vec2(q.x - s * 0.5, q.y - s * 0.2887)));
        if (p_kind == 4) {
            float an = atan(g.x, g.y);
            float spoke = min(min(abs(sin(an)) + step(cos(an), 0.0) * 9.0, abs(sin(an - TAU / 3.0)) + step(cos(an - TAU / 3.0), 0.0) * 9.0), abs(sin(an + TAU / 3.0)) + step(cos(an + TAU / 3.0), 0.0) * 9.0);
            d = min(d, spoke * length(g));
        }
    } else { vec2 q = rot(PI * 0.25) * p * vec2(1.0); d = min(seg_grid(q, 0.0, s), seg_grid(q, PI * 0.5, s)); node = length(mod(q, s) - s * 0.5); }
    float w = p_width * u_scale * 0.5;
    float line = sat(w - d + 0.5), halo = exp(-d / (w * 4.0 + 1.0)) * 0.45 * p_glow;
    float wave = pow(sat(noise(p / (s * 2.0) + vec2(u_time * 1.2, -u_time * 0.7)) * 1.8 - 0.8), 2.0) * p_pulse * 3.0;
    vec3 col = mix(p_color, p_color2, sat(wave));
    float nodes = p_nodes > 0.0 ? sat(p_nodes * u_scale - node + 0.5) : 0.0;
    vec3 light = col * (line + halo * (1.0 + wave)) + p_color2 * nodes;
    return combine(uv, light, max(line, nodes));
}
