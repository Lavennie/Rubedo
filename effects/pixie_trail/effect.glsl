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

vec2 path(float s) {
    vec2 A = vec2(p_x1 * aspect(), p_y1), B = vec2(p_x2 * aspect(), p_y2), n = vec2(-(B - A).y, (B - A).x);
    return mix(A, B, s) + n * p_curve * sin(s * PI) * 0.6 + n * 0.03 * sin(s * 18.0);
}
vec3 effect(vec2 uv) {
    vec2 p = uv * vec2(aspect(), 1.0); float head = mod(u_time / p_travel, 1.0 + p_tail + 0.3); vec3 light = vec3(0.0);
    for (int i = 0; i < 150; i++) {
        float f = float(i), s = f / 150.0, age = (head - s) / p_tail;
        if (age < 0.0 || age > 1.0 || s > 1.0) continue;
        vec2 h = hash22(vec2(f, 3.0)) - 0.5;
        vec2 q = path(s) + h * (0.015 + age * 0.11) + vec2(0.0, age * age * 0.07);
        vec2 e = p - q; float sz = 0.009 * p_size * (0.3 + hash11(f) * 1.2) * (1.0 - age);
        if (dot(e, e) > 0.01) continue;
        float tw = 0.5 + 0.5 * sin(u_time * 14.0 + f * 2.1);
        light += mix(p_color, p_color2, hash11(f + 2.0)) * (gl(length(e), sz * 0.6) + gl(e.x, sz * 2.4) * gl(e.y, sz * 0.25) + gl(e.y, sz * 2.4) * gl(e.x, sz * 0.25)) * (0.35 + tw) * (1.0 - age) * p_amount;
    }
    if (head <= 1.0) { float d = length(p - path(head)); light += p_color * gl(d, 0.035 * p_size) + vec3(1.0) * gl(d, 0.01 * p_size); }
    return combine(uv, light, luma(light));
}
