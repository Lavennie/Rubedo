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
    vec2 p = uv * vec2(aspect(), 1.0); float t = t_speed, W = aspect();
    float g = p_creep > 0.0 ? smoothstep(0.0, 1.0, u_time / p_creep) : 1.0;
    float reach = p_amount * g;
    float edge = min(min(p.x, W - p.x), min(p.y, 1.0 - p.y));
    vec3 col = tex(uv); float m = 0.0;
    if (p_style == 0) {
        vec2 w = p + 0.09 * vec2(noise(p * 6.0 + t) - 0.5, noise(p * 6.0 + 9.0 - t) - 0.5);
        for (int side = 0; side < 4; side++) {
            float s = side < 2 ? w.x : w.y, d = side == 0 ? w.y : side == 1 ? 1.0 - w.y : side == 2 ? w.x : W - w.x;
            float cell = s / 0.13, i = floor(cell), h = hash11(i + float(side) * 31.0);
            float len = reach * (0.18 + 0.6 * h), f = sat(d / max(len, 0.001));
            float wob = sin(d * 14.0 - t * 3.0 + h * 20.0) * 0.22 * f;
            float wide = 0.42 * (1.0 - f) * (0.6 + 0.6 * hash11(i + 7.0));
            m = max(m, sat((wide - abs(fract(cell) - 0.5 - wob)) * 0.13 * u_res.y) * step(d, len));
        }
        m = max(m, smoothstep(reach * 0.22, 0.0, edge + (fbm(p * 6.0 + t * 0.3) - 0.5) * 0.15));
    } else if (p_style == 1) {
        vec2 warp = vec2(fbm(p * 4.0 + t * 0.05), fbm(p * 4.0 + 5.0 - t * 0.05)) * 1.8;
        vec3 v = voronoi(p * 6.0 + warp, 0.0), v2 = voronoi(p * 15.0 + warp * 2.0, 0.0);
        float depth = smoothstep(reach * 0.75, 0.0, edge + (fbm(p * 3.0) - 0.5) * 0.25);
        m = max(sat((0.16 * depth - (v.y - v.x)) * 14.0), sat((0.11 * depth * depth - (v2.y - v2.x)) * 12.0));
        col = mix(col, col * vec3(0.55, 0.5, 0.6), depth);
    } else if (p_style == 2) {
        float n = fbm(p * 3.5 + vec2(fbm(p * 7.0 + t * 0.15), fbm(p * 7.0 - t * 0.12)) * 0.9);
        float lvl = edge * 1.6 + (n - 0.5) * 0.9;
        m = smoothstep(reach * 0.8 + 0.012, reach * 0.8 - 0.012, lvl) * step(0.001, reach);
        m = max(m, smoothstep(reach * 0.8 + 0.12, reach * 0.8, lvl) * 0.45 * step(0.001, reach));
    } else {
        vec2 c = vec2(p.x < W * 0.5 ? p.x : W - p.x, p.y < 0.5 ? p.y : 1.0 - p.y);
        float r = length(c), a = atan(c.y, c.x), R = reach * (p.y < 0.5 ? 0.9 : 0.65);
        float spoke = abs(fract(a / (PI * 0.5) * 6.0 + 0.5) - 0.5) * (PI * 0.5) / 6.0 * r;
        float sag = sin(fract(a / (PI * 0.5) * 6.0 + 0.5) * PI) * 0.016;
        float ring = abs(fract((r + sag) / 0.055) - 0.5) * 0.055;
        float lw = 0.0011;
        m = sat((lw - min(spoke, ring)) * u_res.y + 0.6) * step(r, R) * 0.85;
    }
    col = mix(col, p_color, sat(m));
    for (int i = 0; i < 9; i++) {
        float f = float(i); if (hash11(f + 2.0) > p_eyes) continue;
        vec2 h = hash22(vec2(f, 17.0)); int side = i % 4;
        float off = 0.04 + 0.07 * h.y;
        vec2 c = side == 0 ? vec2(off, 0.15 + 0.7 * h.x) : side == 1 ? vec2(W - off, 0.15 + 0.7 * h.x) : side == 2 ? vec2(0.15 * W + 0.7 * W * h.x, off) : vec2(0.15 * W + 0.7 * W * h.x, 1.0 - off);
        float blink = smoothstep(0.02, 0.08, abs(fract(u_time * (0.11 + 0.1 * h.x) + h.y) - 0.5));
        float show = sat(g * 2.0 - 0.6 - h.x * 0.4);
        float sz = 0.011 * (0.7 + h.y);
        for (int k = -1; k <= 1; k += 2) {
            vec2 q = p - c - vec2(float(k) * sz * 2.1, 0.0);
            q = rot(float(k) * -0.3) * q;
            col = mix(col, p_color, gl(length(q), sz * 2.6) * 0.8 * show);
            col = screen(col, p_glow * (gl(length(q * vec2(1.0, 2.2 / max(blink, 0.05))), sz) * 1.5 + gl(length(q), sz * 1.8) * 0.3) * blink * show);
            col += vec3(1.0, 0.9, 0.7) * gl(length(q * vec2(2.5, 1.2)), sz * 0.45) * blink * show * 0.6;
        }
    }
    return col;
}
