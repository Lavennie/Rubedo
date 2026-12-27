vec3 combine(vec2 uv, vec3 light, float cover) {
    vec3 c = tex(uv) * (1.0 - p_darken);
    light *= p_opacity; cover = sat(cover) * p_opacity;
    if (p_blend == 0) return screen(c, light);
    if (p_blend == 1) return c + light;
    if (p_blend == 2) return c * (1.0 - cover) + light;
    return c + light * (1.0 - smoothstep(0.15, 0.6, luma(tex(uv))));
}

vec3 effect(vec2 uv) {
    float n = float(p_bars), x = uv.x, y;
    vec2 d = rel(uv, vec2(0.5));
    if (p_style == 3) { x = fract(atan(d.x, -d.y) / TAU); y = (length(d) - 0.22) / p_height; }
    else y = (p_base - uv.y) / p_height;
    if (p_style == 1) { y = abs(uv.y - 0.5) * 2.0 / p_height; }
    float i = floor(x * n), f = fract(x * n);
    float t = t_speed * 2.0;
    float level = sat(0.15 + 0.85 * pow(noise(vec2(i * 0.7, t * 1.7)), 1.6) * 1.2 + 0.2 * sin(t * PI) * exp(-i / n * 4.0));
    float bar = step(0.15, f) * step(f, 0.85);
    float v = bar * sat((level - y) * p_height * u_res.y + 0.5) * step(0.0, y);
    if (p_style == 2) v *= step(0.25, fract(y * 18.0));
    float halo = step(0.0, y) * exp(-max(0.0, y - level) * p_height * u_res.y / (10.0 * u_scale + 1.0)) * exp(-pow((f - 0.5) * 2.4, 2.0)) * 0.3 * p_glow;
    vec3 col = mix(p_color, p_color2, sat(y));
    return combine(uv, col * (v + halo * (1.0 - v)), v);
}
