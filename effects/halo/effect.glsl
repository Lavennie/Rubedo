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
    float k = p_appear > 0.0 ? sat(u_time / p_appear) : 1.0; vec3 col = tex(uv);
    vec2 q = rel(uv, vec2(p_center_x, p_center_y)) / p_radius; float px = 1.0 / (p_radius * u_res.y);
    float bob = sin(u_time * 2.0) * 0.07 * p_float_;
    if (p_what == 1 || p_what == 2) {
        vec2 w = vec2(abs(q.x) - 0.78, q.y - 0.15);
        float beat = sin(u_time * 2.6) * 0.16 * p_flap;
        w = rot(beat) * w;
        float cover = 0.0, shade = 1.0;
        for (int row = 0; row < 3; row++) {
            float fr = float(row); int n = 9 - row * 2;
            for (int i = 0; i < n; i++) {
                float s = float(i) / float(n - 1);
                vec2 root = vec2(0.1 + s * (1.35 - fr * 0.3), -0.45 - sin(s * 2.2) * 0.45 + fr * 0.1);
                float ang = mix(1.45, 0.25, s);
                float len = (0.55 + 0.75 * s) * (1.0 - fr * 0.27);
                vec2 e = rot(-ang) * (w - root) - vec2(len * 0.5, 0.0);
                float d = (length(e / vec2(len * 0.55, 0.12 - fr * 0.012)) - 1.0) * 0.1;
                float a = sat(0.5 - d / px);
                if (a > 0.0) { float sh = 0.8 + 0.1 * fr + 0.14 * sat(-e.y * 6.0) - 0.1 * gl(e.y, 0.012) - 0.12 * sat(-d / 0.02 < 1.0 ? 1.0 + d / 0.02 : 0.0);
                    shade = mix(shade, sh, a); cover = max(cover, a); }
            }
        }
        float aura_ = gl(length(vec2(abs(q.x) - 1.5, q.y + 0.3)), 0.9);
        col = screen(col, p_color * aura_ * 0.3 * p_glow_amount * k);
        col = mix(col, mix(vec3(1.0), p_color, 0.1) * shade, cover * k);
    }
    if (p_what <= 1) {
        vec2 h = q - vec2(0.0, -1.32 + bob);
        float d = (length(h / vec2(0.62, 0.19)) - 1.0) * 0.19;
        float ring = abs(d) - 0.04;
        col = screen(col, p_color * gl(d, 0.14) * p_glow_amount * 0.8 * k);
        col = mix(col, mix(p_color, vec3(1.0), 0.35 + 0.35 * sat(sin(atan(h.y, h.x) * 2.0 + u_time * 2.0))), sat(0.5 - ring / px) * k);
    } else if (p_what == 3) {
        vec2 h = vec2(abs(q.x) - 0.45, q.y + 0.92);
        float base = length(h - vec2(0.26, -0.16)) - 0.42, cut = length(h - vec2(0.38, -0.34)) - 0.4;
        float horn = max(base, -cut);
        col = screen(col, p_color * gl(max(horn, 0.0), 0.14) * 0.6 * p_glow_amount * k);
        col = mix(col, p_color * (0.75 - h.y * 0.5), sat(0.5 - horn / px) * k);
        float tail = 1e3; vec2 prev = vec2(0.6, 0.8);
        for (int i = 1; i <= 20; i++) { float s = float(i) / 20.0; vec2 at = vec2(0.6 + s * 1.1, 0.8 + sin(s * 5.0 - 1.0 + sin(u_time * 2.0) * 0.6) * 0.35 - s * 0.45); tail = min(tail, seg(q, prev, at) - 0.055 * (1.0 - s * 0.6)); prev = at; }
        vec2 tip = q - prev; tail = min(tail, max(abs(tip.x) * 0.9 + abs(tip.y) * 0.9 - 0.2, -1.0));
        col = mix(col, p_color * 0.75, sat(0.5 - tail / px) * k);
    } else if (p_what == 4) {
        vec2 h = q - vec2(0.0, -1.18 + bob * 0.5);
        float x = h.x / 0.62, f = abs(fract(x * 2.0) - 0.5) * 2.0;
        float top = -0.3 + 0.3 * (1.0 - f);
        float d = max(max(abs(h.x) - 0.62, h.y - 0.18), top - h.y);
        for (int i = -2; i <= 2; i++) d = min(d, length(h - vec2(float(i) * 0.31, -0.34)) - 0.065);
        col = screen(col, p_color * gl(max(d, 0.0), 0.16) * 0.7 * p_glow_amount * k);
        vec3 gold = p_color * (0.75 + 0.35 * sat(sin(h.x * 7.0 + u_time * 1.5) * 0.5 + 0.5) - h.y * 0.3);
        col = mix(col, gold, sat(0.5 - d / px) * k);
        for (int i = -1; i <= 1; i++) { float g = length(h - vec2(float(i) * 0.34, 0.07)) - 0.07; col = mix(col, i == 0 ? vec3(0.9, 0.1, 0.2) : vec3(0.15, 0.45, 1.0), sat(0.5 - g / px) * k); }
    }
    return col;
}
