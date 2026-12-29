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
    vec2 p = uv * vec2(aspect(), 1.0); vec3 light = vec3(0.0); float cov = 0.0;
    for (int i = 0; i < p_count; i++) {
        float f = float(i); vec2 h = hash22(vec2(f, 5.0)); float depth = 0.45 + 0.55 * hash11(f + 3.0), s = 0.032 * p_size * depth;
        float y = fract(h.y - t_speed * depth) * 1.2 - 0.1, x = h.x * aspect() + sin(u_time * 0.8 + f) * 0.04 * p_sway;
        vec2 q = p - vec2(x, y); if (dot(q, q) > s * s * 9.0) continue;
        q = rot(sin(u_time * 0.7 + f * 2.0) * 0.3 * p_sway) * q / s;
        float d = 1e3;
        for (int k = 0; k < 4; k++) { vec2 a = floor(hash22(vec2(f, float(k))) * 3.0) - 1.0, b = floor(hash22(vec2(float(k), f + 31.0)) * 3.0) - 1.0;
            d = min(d, seg(q, a * vec2(0.55, 0.9), b * vec2(0.55, 0.9))); }
        d = min(d, seg(q, vec2(0.0, -0.9), vec2(0.0, 0.9)));
        float fade = (0.6 + 0.4 * sin(u_time * 2.0 + f * 1.7)) * smoothstep(-0.1, 0.1, y) * smoothstep(1.1, 0.85, y) * depth * energy(vec2(x / aspect(), sat(y)), 1.0);
        float core = sat((0.11 - d) * s * u_res.y + 0.5);
        light += (mix(p_color, vec3(1.0), 0.55) * core + p_color * gl(d, 0.5) * 0.7 * p_glow_amount) * fade;
        cov = max(cov, core * fade);
    }
    return combine(uv, light, cov);
}
