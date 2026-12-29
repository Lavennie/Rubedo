vec3 combine(vec2 uv, vec3 light, float cover) {
    vec3 c = tex(uv) * (1.0 - p_darken);
    light *= p_opacity; cover = sat(cover) * p_opacity;
    if (p_blend == 1) return c + light;
    if (p_blend == 2) return c * (1.0 - cover) + light;
    if (p_blend == 3) return c + light * (1.0 - smoothstep(0.15, 0.6, luma(tex(uv))));
    if (p_blend == 4) return c * sat(vec3(1.0 - cover) + light);
    if (p_blend == 5) return mix(c, overlay(c, sat(light / max(cover, 0.05))), cover);
    if (p_blend == 6) return abs(c - sat(light));
    if (p_blend == 7) return c + light * smoothstep(0.3, 0.75, luma(tex(uv)));
    return screen(c, light);
}
float seg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; return length(pa - ba * sat(dot(pa, ba) / max(dot(ba, ba), 1e-8))); }
float gl(float d, float w) { return exp(-d * d / (w * w)); }
vec3 effect(vec2 uv) {
    float H = p_height * (0.55 + 0.9 * u_level), x = uv.x, y = uv.y - p_base, w = p_width * u_scale / u_res.y;
    vec3 light = vec3(0.0); float cover = 0.0;
    vec3 c = mix(p_color, p_color2, x);
    int layers = p_style == 4 ? 3 : p_style == 7 ? 7 : 1;
    for (int k = 0; k < layers; k++) {
        float fk = float(k), v, v2;
        if (p_style == 4) { v = heard_wave(fract(x * 0.6 + fk * 0.17)) * (1.0 - fk * 0.2) + 0.25 * sin(x * 9.0 + u_time * (1.0 + fk) + fk * 2.0) * u_mid;
            v2 = heard_wave(fract((x + 0.004) * 0.6 + fk * 0.17)) * (1.0 - fk * 0.2) + 0.25 * sin((x + 0.004) * 9.0 + u_time * (1.0 + fk) + fk * 2.0) * u_mid;
            c = mix(p_color, p_color2, fk * 0.5); }
        else if (p_style == 7) { float a = fk / 6.0; v = heard_past(x * 0.8 + 0.05, a * 0.5) * 2.0 - 0.6; v2 = heard_past((x + 0.004) * 0.8 + 0.05, a * 0.5) * 2.0 - 0.6; c = mix(p_color, p_color2, a); }
        else { v = heard_wave(x); v2 = heard_wave(x + 0.004); }
        float yy = y + (p_style == 7 ? (fk - 3.0) * H * 0.45 : 0.0);
        float line = v * H, slope = (v2 - v) * H / (0.004 * aspect());
        float d = abs(yy + line) / sqrt(1.0 + slope * slope);
        float ink = sat((w * 0.5 - d) * u_res.y + 0.5), halo = gl(d, w * 2.0 + 0.008) * 0.55 * p_glow;
        if (p_style == 1) { float a = abs(v) * H + w; ink = sat((a - abs(y)) * u_res.y + 0.5) * (0.45 + 0.55 * sat(abs(y) / a)); halo = gl(max(0.0, abs(y) - a), 0.015) * 0.4 * p_glow; }
        else if (p_style == 2) { float n = 90.0, i = floor(x * n), a = abs(heard_wave((i + 0.5) / n)) * H + w; ink = step(0.2, fract(x * n)) * step(fract(x * n), 0.75) * sat((a - abs(y)) * u_res.y + 0.5); halo = 0.0; }
        else if (p_style == 3) { float n = 80.0, i = floor(x * n); vec2 q = vec2((fract(x * n) - 0.5) / n * aspect(), y + heard_wave((i + 0.5) / n) * H); ink = sat((w - length(q)) * u_res.y + 0.5); halo = gl(length(q), w * 3.0) * 0.4 * p_glow; }
        else if (p_style == 5) { vec2 q = rel(uv, vec2(0.5, p_base)); float a = abs(atan(q.x, q.y)) / PI, R = 0.24 + heard_wave(a) * H * 0.6 * sin(a * PI * 0.96 + 0.06) + u_beat * 0.02;
            float dd = abs(length(q) - R); ink = sat((w * 0.5 - dd) * u_res.y + 0.5); halo = gl(dd, w * 2.0 + 0.012) * 0.55 * p_glow; c = mix(p_color, p_color2, a); }
        else if (p_style == 6) { float jag = (noise(vec2(x * 120.0, floor(u_time * 30.0))) - 0.5) * 0.04 * (0.3 + u_treble); d = abs(y + line + jag);
            ink = sat((w * 0.4 - d) * u_res.y + 0.5); halo = (gl(d, w * 2.0 + 0.004) + exp(-d * 30.0) * 0.4 * u_level) * p_glow; c = mix(c, vec3(1.0), ink * 0.7); }
        float fade = p_style == 7 ? 1.0 - fk * 0.09 : 1.0;
        light += c * (ink + halo * (1.0 - ink)) * fade; cover = max(cover, ink);
    }
    return combine(uv, light, cover);
}
