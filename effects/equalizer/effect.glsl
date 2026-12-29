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
    float n = float(p_bars), x = uv.x, y;
    vec2 d = rel(uv, vec2(0.5, p_style == 3 ? 0.5 : p_base));
    if (p_style == 3) { d = rel(uv, vec2(0.5)); x = abs(atan(d.x, -d.y)) / PI; y = (length(d) - 0.2) / p_height; }
    else if (p_style == 1) y = abs(uv.y - 0.5) * 2.0 / p_height;
    else if (p_style == 8) y = uv.y / p_height;
    else if (p_style == 9) { x = 1.0 - uv.y; y = min(uv.x, 1.0 - uv.x) * aspect() / p_height; }
    else y = (p_base - uv.y) / p_height;
    float i = floor(x * n), f = fract(x * n), px = p_height * u_res.y;
    float level = heard_spec((i + 0.5) / n);
    if (p_style == 4) level = heard_spec(x);
    level = 0.02 + level * level * 0.98;
    float bar = step(0.15, f) * step(f, 0.85);
    float v = bar * sat((level - y) * px + 0.5) * step(0.0, y);
    float halo = step(0.0, y) * exp(-max(0.0, y - level) * px / (10.0 * u_scale + 1.0)) * exp(-pow((f - 0.5) * 2.4, 2.0)) * 0.3 * p_glow;
    vec3 col = mix(p_color, p_color2, sat(y));
    if (p_style == 2) v *= step(0.25, fract(y * 18.0));
    else if (p_style == 4) { v = sat((level - y) * px + 0.5) * step(0.0, y) * (0.3 + 0.7 * sat(y / level)); halo = gl((y - level) * px, 3.0 + 8.0 * p_glow) * p_glow; col = mix(p_color, p_color2, x); }
    else if (p_style == 5) { float cellh = (aspect() / n) / p_height; float k = floor(y / cellh); vec2 q = vec2(f - 0.5, fract(y / cellh) - 0.5);
        v = sat((0.38 - length(q)) * u_res.x / n) * step(0.0, y) * step((k + 0.5) * cellh, level); halo *= 0.4; }
    else if (p_style == 6) { float h = level * (0.55 + 0.45 * hash11(i + 3.0)); v = step(0.04, f) * step(y, h) * step(0.0, y);
        vec2 w = vec2(fract(f * 4.0), fract(y * p_height * 46.0)); float lit = step(0.3, w.x) * step(w.x, 0.8) * step(0.35, w.y) * step(w.y, 0.8) * step(0.45, hash21(vec2(floor(f * 4.0) + i * 9.0, floor(y * p_height * 46.0))));
        col = mix(p_color * 0.45, p_color2 * 1.3, lit * sat(0.3 + level)); halo = 0.0; }
    else if (p_style == 7) { float lick = fbm(vec2(x * n * 1.3, y * 6.0 - u_time * 6.0)); float top = level * (0.6 + 0.9 * lick);
        v = sat((top - y) / max(top, 0.01) * 2.0) * step(0.0, y) * smoothstep(0.0, 0.3, f) * smoothstep(1.0, 0.7, f); col = mix(p_color2, p_color, sat(y / max(top, 0.01))); col += vec3(0.6, 0.5, 0.2) * sat(1.0 - y / max(top, 0.01) * 2.0); halo *= 0.3; }
    return combine(uv, col * (v + halo * (1.0 - v)), v);
}
