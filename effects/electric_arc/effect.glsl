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
    vec2 A = vec2(p_x1 * aspect(), p_y1), B = vec2(p_x2 * aspect(), p_y2), p = uv * vec2(aspect(), 1.0), ab = B - A;
    float L = max(length(ab), 1e-4); vec2 dir = ab / L, nrm = vec2(-dir.y, dir.x);
    float x = dot(p - A, dir) / L, y = dot(p - A, nrm), ends = sat(x * 6.0) * sat((1.0 - x) * 6.0), tick = floor(t_speed * 14.0);
    float core = 0.0, halo = 0.0;
    for (int i = 0; i < p_count; i++) {
        float f = float(i), off = (fbm(vec2(x * L * 9.0 + f * 13.0, tick * 1.7 + f)) - 0.5) * 0.22 * p_jag * ends
                               + (noise(vec2(x * L * 45.0, tick * 3.1 + f * 7.0)) - 0.5) * 0.03 * p_jag * ends;
        float along = max(max(-x, x - 1.0), 0.0) * L, d = length(vec2(y - off, along)), w = 0.0016 * p_width * (i == 0 ? 1.6 : 0.8);
        core += gl(d, w * 1.5); halo += gl(d, w * 9.0) * 0.45;
        float from = hash11(f + tick * 0.13) * 0.8 + 0.1, bx = x - from;
        if (bx > 0.0 && bx < 0.25 && p_branches > 0.0) {
            float boff = off + bx * L * (hash11(f * 3.0 + tick) - 0.5) * 2.0 + (noise(vec2(bx * 60.0, tick + f)) - 0.5) * 0.05;
            core += gl(y - boff, w) * (1.0 - bx * 4.0) * p_branches; halo += gl(y - boff, w * 6.0) * 0.2 * (1.0 - bx * 4.0) * p_branches;
        }
    }
    float tips = gl(length(p - A), 0.035) + gl(length(p - B), 0.035);
    vec3 light = p_color * (halo + tips) + p_color2 * (core + tips * 0.4);
    return combine(uv, light, core);
}
