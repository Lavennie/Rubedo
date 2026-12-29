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

vec3 effect(vec2 uv) {
    vec2 p = rel(uv, vec2(p_center_x, p_center_y)); vec3 col = tex(uv);
    float k = moment(p_duration, p_every); if (k >= 1.0) return col;
    float run = 1.0 - pow(1.0 - k, 3.0), fade = 1.0 - smoothstep(0.65, 1.0, k);
    if (p_style == 1) {
        float a = atan(p.y, p.x), n = float(p_count), i = mod(floor(a / TAU * n + 0.5), n), off = (fract(a / TAU * n + 0.5) - 0.5) * TAU / n * length(p);
        float h = hash11(i + 3.0), r = length(p), out_ = p_radius * run * (0.75 + 0.5 * h), in_ = p_radius * pow(k, 1.4) * (0.75 + 0.5 * h) + p_radius * 0.12;
        float w = 0.008 * p_size * sat((r - in_) / max(out_ - in_, 1e-3));
        float d = max(abs(off) - w, max(in_ - r, r - out_));
        col = mix(col, vec3(0.08), ink(d - 0.0035) * fade);
        col = mix(col, mod(i, 2.0) < 1.0 ? p_color : p_color2, ink(d) * fade);
        float ring = abs(r - p_radius * run * 0.55) - 0.016 * p_size * (1.0 - k);
        return mix(col, p_color, ink(ring) * (1.0 - k));
    }
    for (int i = 0; i < p_count; i++) {
        float f = float(i); vec2 h = hash22(vec2(f, 6.0));
        float a = (f + h.x * 0.8) / float(p_count) * TAU, dist = p_radius * run * (0.35 + 0.8 * h.y);
        vec2 at = vec2(cos(a), sin(a)) * dist + vec2(0.0, k * k * 0.12 * (p_style == 4 ? -0.6 : 1.0));
        float s = 0.026 * p_size * (0.5 + hash11(f + 1.0)) * (1.0 - 0.7 * k);
        vec2 e = p - at; if (dot(e, e) > s * s * 5.0 || s < 0.001) continue;
        e = rot((h.x - 0.5) * 14.0 * run) * e / s;
        int kind = p_style == 0 ? i % 5 : p_style == 2 ? 5 : p_style == 3 ? 6 : 4;
        if (p_style == 2 || p_style == 3) e = rot(-(h.x - 0.5) * 12.0 * run) * e;
        float d = kind == 0 ? length(e) - 0.75 : kind == 1 ? max(abs(e.x), abs(e.y)) - 0.7 : kind == 2 ? poly_sd(e, 3.0, 0.6)
                : kind == 3 ? max(abs(e.x) - 1.1, abs(e.y - 0.3 * sin(e.x * 5.0)) - 0.22) : kind == 4 ? abs(length(e) - 0.8) - 0.13 : kind == 5 ? sd_heart(e) : star_sd(e, 5.0, 1.15, 0.5);
        d *= s;
        col = mix(col, vec3(1.0), ink(d - 0.0025) * fade * 0.8);
        vec3 c = hash11(f + 5.0) > 0.5 ? p_color : p_color2;
        col = mix(col, c, ink(d) * fade);
    }
    return col;
}
