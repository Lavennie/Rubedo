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
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c) / p_radius; float r = length(d), px = 2.0 / (p_radius * u_res.y);
    float open = p_grow > 0.0 ? sat(u_time / p_grow) : 1.0;
    if (r > 1.15) return tex(uv) * (1.0 - p_darken);
    float z = sqrt(max(0.0, 1.0 - min(r * r, 1.0)));
    vec2 s = d / (0.55 + 0.45 * z) * p_radius / p_cells;                   // wrapped round the dome
    vec2 k = vec2(1.0, 1.732), A = mod(s, k) - k * 0.5, B = mod(s - k * 0.5, k) - k * 0.5, g = dot(A, A) < dot(B, B) ? A : B, id = s - g;
    float hex = 0.5 - max(abs(g.x), dot(abs(g), vec2(0.5, 0.866)));
    float line = smoothstep(0.06, 0.02, hex);
    float t = t_speed, hit = 0.0;
    for (int i = 0; i < 3; i++) { float f = float(i), ph = t * 0.7 + f / 3.0, k2 = fract(ph); vec2 h = hash22(vec2(floor(ph), f)) * 1.4 - 0.7;
        hit += gl(length(d - h) - k2 * 0.9, 0.08) * (1.0 - k2); }
    hit *= p_pulse;
    float flick = step(0.93, hash21(id + floor(t * 6.0))) * 0.5;
    float fres = pow(r, 4.0), wall = sat((1.0 - r) / px + 0.5) * step(1.0 - open * 2.0, d.y);
    vec3 col = src(uv - d * p_radius * fres * 0.12 * p_bend * wall / vec2(aspect(), 1.0)) * (1.0 - p_darken);
    vec3 light = p_color * (line * (0.25 + fres + hit * 2.0) + fres * 0.7 + flick * fres + hit * 0.35) * wall;
    light += p_color * gl(r - 1.0, 0.03) * step(1.0 - open * 2.0, d.y);
    return screen(col, light * p_opacity);
}
