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
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)); float r = length(d), a = atan(d.y, d.x);
    if (p_shape == 1) r = max(abs(d.x), abs(d.y));
    else if (p_shape == 2) { vec2 q = abs(d); r = max(q.x * 0.866 + q.y * 0.5, q.y); }
    else if (p_shape == 3) { float x = atan(d.x, -d.y); float k = abs(x) / PI; r = r / (0.55 + 0.75 * (13.0 * k - 22.0 * k * k + 10.0 * k * k * k) / (6.0 - 5.0 * k)); }
    else if (p_shape == 4) r = r / (0.75 + 0.35 * pow(abs(cos(a * 2.5 + PI * 0.25)), 3.0));
    if (p_shape >= 5 && p_shape < 12) r = gauge(p_shape - 5, d);
    float s = p_spacing * u_scale / u_res.y, x = r / s - t_speed * 2.0 + (p_shape == 12 ? a / TAU : 0.0);
    float dist = abs(fract(x) - 0.5) * s * u_res.y, w = p_width * u_scale * 0.5;
    float line = sat(w - dist + 0.5), halo = exp(-dist / (w * 2.0 + 2.0)) * 0.35 * p_glow;
    float fade = exp(-r / p_fade * 1.6);
    vec3 col = mix(p_color, hsv2rgb(vec3(fract(floor(x) * 0.13), 0.75, 1.0)), p_rainbow);
    return combine(uv, col * (line + halo) * fade, line * fade);
}
