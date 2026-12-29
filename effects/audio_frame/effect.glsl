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
    vec2 p = uv * vec2(aspect(), 1.0), e = min(p, vec2(aspect(), 1.0) - p);
    float d = min(e.x, e.y), along = e.x < e.y ? p.y : p.x, len = e.x < e.y ? 1.0 : aspect();
    float x = abs(along / len * 2.0 - 1.0), peri = atan(p.y - 0.5, p.x - aspect() * 0.5) / TAU + 0.5;
    vec3 light = vec3(0.0), c = mix(p_color, p_color2, x); float cover = 0.0;
    if (p_style == 0) { float n = floor(len * 46.0), i = floor(along / len * n), h = p_size * pow(heard_spec(abs((i + 0.5) / n * 2.0 - 1.0)), 1.5) + 0.003;
        float f = fract(along / len * n); cover = step(0.18, f) * step(f, 0.82) * sat((h - d) * u_res.y + 0.5);
        light = c * (cover + gl(max(0.0, d - h), 0.01) * 0.25 * p_glow); }
    else if (p_style == 1) { float v = u_level * 0.6 + u_beat * 0.6; c = mix(p_color, p_color2, sat(u_treble * 1.5 - u_bass * 0.5 + 0.3));
        light = c * (exp(-d / (p_size * (0.15 + v))) * (0.25 + v * 1.1) * (0.5 + 0.5 * p_glow)); cover = sat(luma(light)); }
    else if (p_style == 2) { float h = p_size * 0.45 + heard_wave(fract(peri * 2.0)) * p_size * 0.8 * sin(fract(peri * 2.0) * PI);
        float dd = abs(d - h); cover = sat((0.004 - dd) * u_res.y + 0.5); light = mix(p_color, p_color2, sin(peri * TAU * 2.0 + u_time) * 0.5 + 0.5) * (cover + gl(dd, 0.015) * 0.6 * p_glow); }
    else if (p_style == 3) { for (int k = 0; k < 4; k++) { vec2 at = vec2(k % 2 == 0 ? 0.0 : aspect(), k < 2 ? 0.0 : 1.0); float lvl = k == 0 ? u_bass : k == 1 ? u_mid : k == 2 ? u_treble : u_level;
            float r = length(p - at), R = p_size * (1.0 + 5.0 * lvl * lvl); light += mix(p_color, p_color2, float(k) / 3.0) * (exp(-r / R * 2.5) * lvl * 1.3 + gl(r - R, 0.006) * lvl * p_glow); }
        cover = sat(luma(light)); }
    else if (p_style == 4) { float n = 72.0, i = floor(peri * n); float ang = ((i + 0.5) / n - 0.5) * TAU;
        vec2 half_ = vec2(aspect(), 1.0) * 0.5 - p_size * 0.5, dir = vec2(cos(ang), sin(ang)); float t = min(half_.x / max(abs(dir.x), 1e-4), half_.y / max(abs(dir.y), 1e-4));
        float lvl = heard_spec(abs(fract((i + 0.5) / n + u_beats * 0.125) * 2.0 - 1.0)); float r = length(p - vec2(aspect(), 1.0) * 0.5 - dir * t);
        c = mix(p_color, p_color2, step(0.5, fract((i + u_beats) * 0.5))); cover = sat((p_size * 0.09 - r) * u_res.y) * (0.25 + lvl);
        light = c * (cover + gl(r, p_size * 0.3) * lvl * p_glow); }
    else { float col_ = floor(p.x * 30.0), lvl = heard_past(abs(col_ / (30.0 * aspect()) * 2.0 - 1.0), 0.05);
        float h = p_size * (0.3 + 3.0 * lvl * lvl) * (0.6 + 0.8 * hash11(col_)); float f = (fract(p.x * 30.0) - 0.5) / 30.0;
        float drop = min(max(abs(f) - 0.008, p.y - h), length(vec2(f, p.y - h)) - 0.012);
        drop = min(drop, p.y - p_size * 0.2 - 0.01 * sin(p.x * 30.0 + u_time)); cover = sat(0.5 - drop * u_res.y);
        c = mix(p_color, p_color2, sat(p.y / max(h, 0.01))); light = c * (cover * (0.85 + 0.25 * gl(f + 0.004, 0.003)) + gl(max(drop, 0.0), 0.01) * 0.3 * p_glow); }
    return combine(uv, light, cover);
}
