vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = uv - c; float k = u_beat * p_amount, b = u_bass * p_amount;
    if (p_style == 0) return src(c + d / (1.0 + 0.12 * k));
    if (p_style == 1) { vec2 j = vec2(hash11(floor(u_time * 30.0)), hash11(floor(u_time * 30.0) + 7.0)) - 0.5; return src(c + d / (1.0 + 0.05 * p_amount) + j * 0.05 * k); }
    if (p_style == 2) { vec2 o = d * 0.05 * (k + b * 0.4) + vec2(0.006 * k, 0.0); return vec3(src(uv + o).r, tex(uv).g, src(uv - o).b); }
    if (p_style == 3) { vec3 col = tex(uv); vec3 hue = p_color; vec3 h = rgb2hsv(hue); hue = hsv2rgb(vec3(fract(h.x + u_beats * 0.27), h.y, h.z)); return mix(col, screen(col, hue), sat(k * 0.85)); }
    if (p_style == 4) { vec2 q = rel(uv, c); float r = length(q), front = u_since * 1.1, ring = exp(-pow((r - front) / 0.06, 2.0)) * exp(-u_since * 2.5) * p_amount;
        return src(uv - d / max(length(d), 1e-3) * ring * 0.05 * sin((r - front) * 70.0)) + ring * 0.12; }
    if (p_style == 5) { float row = floor(uv.y * 24.0), h = hash11(row + u_beats * 31.0); float o = step(0.6, h) * (hash11(row * 3.0 + u_beats) - 0.5) * 0.18 * k;
        return vec3(src(uv + vec2(o * 1.4, 0.0)).r, src(uv + vec2(o, 0.0)).g, src(uv + vec2(o * 0.6, 0.0)).b); }
    if (p_style == 6) { vec2 q = rel(uv, c) / p_radius; float r = length(q); float f = 1.0 - 0.45 * sat(1.0 - r * r) * b * b; return src(c + d * f); }
    if (p_style == 7) { float n = 40.0, i = floor(uv.x * n); float v = heard_spec(abs((i + 0.5) / n * 2.0 - 1.0)); return src(uv + vec2(0.0, (v - 0.35) * 0.09 * p_amount * (mod(i, 2.0) * 2.0 - 1.0))); }
    if (p_style == 8) { vec3 col = tex(uv); float v = 1.0 + (u_level - 0.55) * 0.8 * p_amount + u_beat * 0.25 * p_amount; return mix(vec3(luma(col)), col, 1.0 + 0.4 * k) * v; }
    if (p_style == 9) { vec2 px = vec2(2.0 * u_scale) / u_res; vec3 gx = src(uv + vec2(px.x, 0.0)) - src(uv - vec2(px.x, 0.0)), gy = src(uv + vec2(0.0, px.y)) - src(uv - vec2(0.0, px.y));
        float edge = sat(length(vec2(length(gx), length(gy))) * 2.0); vec3 hue = hsv2rgb(vec3(fract(uv.x * 0.4 + u_beats * 0.21), 0.8, 1.0));
        return mix(tex(uv), tex(uv) * 0.25 + hue * edge * 1.6, sat(k * 1.2 + u_level * 0.3 * p_amount)); }
    if (p_style == 10) { float side = mod(u_beats, 4.0); vec2 q = uv; if (side == 1.0 && q.x > c.x) q.x = 2.0 * c.x - q.x; if (side == 3.0 && q.y > c.y) q.y = 2.0 * c.y - q.y; return mix(tex(uv), src(q), sat(p_amount)) + u_beat * 0.08 * p_amount; }
    vec2 q = rot(exp(-u_since * 7.0) * 0.16 * p_amount * (mod(u_beats, 2.0) * 2.0 - 1.0)) * rel(uv, c) / (1.0 + 0.1 * k);
    return src(unrel(q, c));
}
