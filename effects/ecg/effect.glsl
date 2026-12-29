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

float wave(float x) {
    float k = fract(x);
    return 0.12 * exp(-pow((k - 0.2) * 22.0, 2.0)) - 0.16 * exp(-pow((k - 0.37) * 70.0, 2.0)) + exp(-pow((k - 0.41) * 55.0, 2.0)) - 0.3 * exp(-pow((k - 0.455) * 70.0, 2.0)) + 0.24 * exp(-pow((k - 0.65) * 13.0, 2.0));
}
vec3 effect(vec2 uv) {
    float best = 1e6, sweep = fract(t_bpm / 60.0 / p_beats);
    vec2 px = uv * u_res;
    for (int i = -12; i <= 12; i++) {
        float x0 = px.x + float(i) * 1.0, x1 = x0 + 1.0;
        vec2 a = vec2(x0, (p_y - wave(x0 / u_res.x * p_beats) * p_amplitude) * u_res.y), b = vec2(x1, (p_y - wave(x1 / u_res.x * p_beats) * p_amplitude) * u_res.y);
        vec2 e = b - a; float h = sat(dot(px - a, e) / dot(e, e)); best = min(best, length(px - a - e * h));
    }
    float w = p_width * u_scale * 0.5;
    float line = sat(w - best + 0.5), g = exp(-best / (w * 3.0 + 2.0)) * 0.5 * p_glow;
    float age = fract(sweep - uv.x), fade = p_trail == 1 ? pow(1.0 - age, 2.0) : 1.0;
    vec3 light = p_color * (line + g) * fade;
    if (p_trail == 1) { vec2 head = vec2(sweep, p_y - wave(sweep * p_beats) * p_amplitude); light += vec3(1.0) * exp(-length(rel(uv, head)) * u_res.y / (w * 3.0 + 1.0)); }
    return combine(uv, light, line * fade);
}
