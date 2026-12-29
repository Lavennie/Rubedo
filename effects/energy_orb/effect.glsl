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
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)) / (p_radius * max(0.05, p_charge)); float r = length(d), a = atan(d.y, d.x), t = t_speed;
    float core = gl(r, 0.45), halo = gl(r, 1.3), arcs = 0.0;
    if (p_style == 0) for (int i = 0; i < 5; i++) {
        float f = float(i), wob = afbm(a + f * 2.0, 3.0, f * 7.0 + floor(t * 9.0)) - 0.5;
        float ringr = 0.55 + 0.75 * hash11(f + floor(t * 9.0) * 0.37);
        arcs += gl(r - ringr - wob * 0.9, 0.022) * smoothstep(0.35, 0.6, afbm(a * 1.0 + f, 2.0, t * 3.0 + f));
    }
    else if (p_style == 1) { float n = afbm(a, 3.5, r * 2.0 - t * 2.5); arcs = sat((n * 2.3 - r) * 1.3) * step(0.3, r) * 0.9; }
    else if (p_style == 2) { arcs = pow(sat(anoise(a, 7.0, t * 0.6) * 1.6 - 0.35), 3.0) * gl(r, 2.2) * 2.2 + gl(r - 1.05 - 0.03 * sin(t * 3.0), 0.02); }
    else if (p_style == 3) { float n = afbm(a + r * 3.0 - t * 2.0, 3.0, r * 3.0 - t); arcs = smoothstep(0.45, 0.75, n) * gl(r - 0.8, 0.5) * 1.5; core *= smoothstep(0.1, 0.5, r); halo *= 0.8; }
    else if (p_style == 4) { float k = abs(mod(a + t * 0.5, TAU / 6.0) - TAU / 12.0); arcs = gl(k * r, 0.035) * gl(r - 0.8, 0.55) + gl(abs(poly_sd(rot(t * 0.5) * d, 6.0, 1.0)), 0.025); }
    else if (p_style == 6) { float wave = sin(a * 5.0 + t * 3.0) * 0.05 + sin(a * 3.0 - t * 2.0) * 0.06; float body = smoothstep(0.06, -0.02, r - 1.0 - wave);
        float ripple = pow(sat(noise3(vec3(d * 3.5, t * 1.3))), 3.0); arcs = body * (0.25 + ripple * 1.6) + gl(r - 1.0 - wave, 0.035); core *= 0.4; }
    else if (p_style == 7) { float n = fbm3(vec3(rot(t * 0.7 + r * 2.5) * d * 2.6, t)); arcs = smoothstep(0.42, 0.7, n) * gl(r - 0.55, 0.6) * 1.5;
        for (int i = 0; i < 9; i++) { float f = float(i), ph = fract(hash11(f) + t * 0.35); vec2 at = vec2(sin(f * 2.3) * 0.9, -1.0 + ph * 2.4); arcs += gl(length((d - at) * vec2(1.6, 0.8)), 0.09) * sin(ph * PI); } core *= 0.35; }
    else if (p_style == 8) { float n = afbm(a + t * 0.3, 9.0, r * 5.0 - t * 2.0); arcs = pow(sat(n * 1.9 - 0.5), 2.0) * gl(r - 1.0, 0.7) * 3.0 + smoothstep(1.02, 0.9, r) * fbm(d * 5.0 + t) * 0.8; core *= 1.6; }
    else if (p_style == 9) { for (int i = 0; i < 3; i++) { float f = float(i); vec2 q = rot(f * 1.05 + t * (0.9 + f * 0.25)) * d; q.y *= 2.6;
            float m = length(q); arcs += gl(m - 1.2, 0.07) * (0.35 + 0.65 * sat(sin(atan(q.y, q.x) - t * 6.0 - f * 2.0))); } core *= 0.45; halo *= 0.6; }
    else for (int i = 0; i < 24; i++) { float f = float(i), ph = fract(hash11(f) + t * 0.25); vec2 q = d - vec2(cos(f * 2.4 + t), sin(f * 2.4 + t)) * (1.7 - ph * 1.5);
        arcs += sat(1.0 - length(rot(f + t) * q * vec2(5.0, 11.0))) * ph * 1.6; }
    vec3 light = p_color * (halo * 0.6 + arcs * 1.1) + p_color2 * (core * 1.2 + arcs * arcs * 0.6);
    return combine(uv, light * sat(p_charge * 2.0), luma(light));
}
