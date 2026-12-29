float seg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; return length(pa - ba * sat(dot(pa, ba) / max(dot(ba, ba), 1e-8))); }
float gl(float d, float w) { return exp(-d * d / (w * w)); }
float ink(float d) { return sat(0.5 - d * u_res.y); }                       // filled where d < 0
float stroke(float d, float w) { return sat((w - abs(d)) * u_res.y + 0.5); }   // line of half width w
float moment(float dur, float every) { float t = every > 0.0 ? mod(u_time, every) : u_time; return t / max(dur, 0.001); }
float poly_sd(vec2 p, float n, float r) { float a = atan(p.x, -p.y), k = TAU / n; return cos(floor(0.5 + a / k) * k - a) * length(p) - r; }
float star_sd(vec2 p, float n, float r, float inner) {
    float k = PI / n, a = mod(atan(p.x, -p.y), 2.0 * k) - k; vec2 q = length(p) * vec2(cos(a), abs(sin(a)));
    vec2 A = vec2(r, 0.0), B = inner * vec2(cos(k), sin(k)), e = B - A, w = q - A;
    float d = length(w - e * sat(dot(w, e) / dot(e, e)));
    return d * sign(e.x * w.y - e.y * w.x) * -1.0;
}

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
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)) / p_radius; d.y /= max(0.08, 1.0 - p_tilt);
    float r = length(d), px = 1.5 / (p_radius * u_res.y), spin = t_spin * TAU;
    float open = p_grow > 0.0 ? sat(u_time / p_grow) : 1.0;
    float a = atan(d.y, d.x), line = 0.0, inner = 0.0;
    line += sat((0.012 - abs(r - 1.0)) / px + 0.5) + sat((0.007 - abs(r - 0.93)) / px + 0.5) + sat((0.008 - abs(r - 0.68)) / px + 0.5);
    float aa = a + spin, n = p_style == 2 ? 36.0 : 28.0, cell = floor(aa / TAU * n), f = fract(aa / TAU * n) - 0.5;
    vec2 g = vec2(f * TAU / n * r * 0.8, r - 0.805);                       // one glyph of the outer ring
    if (abs(r - 0.805) < 0.1) {
        float m = mod(cell, n);
        for (int i = 0; i < 4; i++) {
            vec2 h = hash22(vec2(m, float(i))), k = hash22(vec2(float(i) + 9.0, m));
            vec2 A = floor(h * 3.0) - 1.0, B = floor(k * 3.0) - 1.0;
            inner += sat((0.006 - seg(g, A * vec2(0.035, 0.05), B * vec2(0.035, 0.05))) / px + 0.5);
        }
    }
    vec2 q = rot(-spin * 1.6) * d;
    if (p_style == 0) {
        line += stroke((poly_sd(q, 3.0, 0.34)) * p_radius, 0.0016) + stroke(poly_sd(rot(PI / 3.0) * q, 3.0, 0.34) * p_radius, 0.0016);
        for (int i = 0; i < 6; i++) { float b = float(i) * TAU / 6.0; line += sat((0.008 - abs(length(q - vec2(sin(b), -cos(b)) * 0.68) - 0.11)) / px + 0.5); }
        line += sat((0.008 - abs(r - 0.22)) / px + 0.5);
    } else if (p_style == 1) {
        for (int i = 0; i < 5; i++) { float b = float(i) * TAU / 5.0, c = b + TAU * 0.4;
            line += sat((0.008 - seg(q, vec2(sin(b), -cos(b)) * 0.68, vec2(sin(c), -cos(c)) * 0.68)) / px + 0.5); }
        line += sat((0.008 - abs(r - 0.3)) / px + 0.5);
    } else {
        float teeth = 0.55 + 0.04 * step(0.5, fract(atan(q.y, q.x) / TAU * 24.0));
        line += sat((0.008 - abs(r - teeth)) / px + 0.5);
        vec2 q2 = rot(spin * 3.0) * d; float a2 = atan(q2.y, q2.x);
        line += sat((0.008 - abs(r - 0.34 - 0.035 * step(0.5, fract(a2 / TAU * 14.0)))) / px + 0.5);
        for (int i = 0; i < 6; i++) { float b = float(i) * TAU / 6.0; line += sat((0.009 - seg(q, vec2(0.0), vec2(cos(b), sin(b)) * 0.55)) / px + 0.5) * step(0.34, r); }
    }
    float sweep = sat((open * TAU - mod(a + PI * 0.5, TAU)) * 6.0 + step(0.999, open));
    line = sat(line) * sweep; inner = sat(inner) * sat(open * 2.0 - 1.0);
    float halo = (gl(r - 0.97, 0.13) + gl(r - 0.68, 0.07) * 0.6 + gl(r, 0.6) * 0.18) * sweep;
    float pulse = 0.85 + 0.15 * sin(u_time * 3.0 + r * 8.0);
    vec3 light = (p_color * (line * 1.1 + halo * 0.5 * p_glow_amount) + p_color2 * (line * 0.35 + inner)) * pulse;
    return combine(uv, light, max(line, inner));
}
