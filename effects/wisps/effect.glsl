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
    vec2 p = rel(uv, vec2(p_center_x, p_center_y)); vec3 light = vec3(0.0);
    for (int i = 0; i < p_count; i++) {
        float f = float(i), h = hash11(f + 0.5), h2 = hash11(f + 7.7);
        vec3 col = mix(p_color, hsv2rgb(vec3(h, 0.6, 1.0)), p_rainbow);
        for (int k = 0; k < 18; k++) {
            float back = float(k) / 18.0, t = t_speed * TAU * (0.5 + h) - back * p_trail * 1.4 + h2 * TAU;
            float R = p_radius * (0.35 + 0.65 * h2 + p_wander * 0.5 * sin(t * 1.7 + f));
            vec2 q = vec2(cos(t), sin(t * (1.0 + p_wander * 0.6)) * (0.35 + 0.65 * h)) * R;
            q = rot(h * PI) * q;
            float s = 0.008 * p_size * (1.0 - back * 0.85);
            light += col * (gl(length(p - q), s) * (1.0 - back) * 0.55 + (k == 0 ? gl(length(p - q), s * 4.0) * 0.6 + gl(length(p - q), s * 0.6) : 0.0));
        }
    }
    return combine(uv, light, luma(light));
}
