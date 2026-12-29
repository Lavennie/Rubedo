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

float glyph(vec2 q, int g) {
    if (g < 10) {   // digits as seven strokes
        int bits[10] = int[](63, 6, 91, 79, 102, 109, 125, 7, 127, 111); int b = bits[g]; float d = 9.0;
        vec2 P[6] = vec2[](vec2(-0.45, -0.8), vec2(0.45, -0.8), vec2(0.45, 0.0), vec2(0.45, 0.8), vec2(-0.45, 0.8), vec2(-0.45, 0.0));
        for (int i = 0; i < 6; i++) if ((b & (1 << i)) != 0) d = min(d, seg(q, P[i], P[(i + 1) % 6]));
        if ((b & 64) != 0) d = min(d, seg(q, P[5], P[2]));
        return d;
    }
    if (g == 10) return min(seg(q, vec2(-0.55, 0.0), vec2(0.55, 0.0)), seg(q, vec2(0.0, -0.55), vec2(0.0, 0.55)));
    if (g == 11) return min(seg(q, vec2(-0.55, -0.22), vec2(0.55, -0.22)), seg(q, vec2(-0.55, 0.22), vec2(0.55, 0.22)));
    if (g == 12) return min(seg(q, vec2(-0.45, -0.45), vec2(0.45, 0.45)), seg(q, vec2(-0.45, 0.45), vec2(0.45, -0.45)));
    if (g == 13) return min(min(seg(q, vec2(-0.55, 0.1), vec2(-0.3, 0.05)), seg(q, vec2(-0.3, 0.05), vec2(-0.1, 0.75))), min(seg(q, vec2(-0.1, 0.75), vec2(0.2, -0.75)), seg(q, vec2(0.2, -0.75), vec2(0.75, -0.75))));
    if (g == 14) return min(min(seg(q, vec2(-0.6, -0.5), vec2(0.6, -0.5)), seg(q, vec2(-0.25, -0.5), vec2(-0.35, 0.7))), seg(q, vec2(0.25, -0.5), vec2(0.35, 0.7)));
    if (g == 15) return min(min(seg(q, vec2(0.45, -0.8), vec2(-0.45, -0.8)), seg(q, vec2(-0.45, -0.8), vec2(0.1, 0.0))), min(seg(q, vec2(0.1, 0.0), vec2(-0.45, 0.8)), seg(q, vec2(-0.45, 0.8), vec2(0.45, 0.8))));
    if (g == 16) { float x = clamp(q.y, -0.6, 0.6); float d = seg(q, vec2(0.0, -0.6), vec2(0.0, 0.6));
        d = min(d, max(abs(length(q - vec2(0.2, -0.6)) - 0.2), q.y + 0.6)); return min(d, max(abs(length(q - vec2(-0.2, 0.6)) - 0.2), 0.6 - q.y)); }
    if (g == 17) return min(abs(length(q - vec2(-0.36, 0.0)) - 0.34), abs(length(q - vec2(0.36, 0.0)) - 0.34));
    return min(abs(length(q * vec2(1.0, 0.9)) - 0.55), seg(q, vec2(-0.55, 0.75), vec2(0.55, -0.75)));
}
float diagram(vec2 q, int k, float t) {
    if (k == 0) return min(min(seg(q, vec2(-1.0, 0.7), vec2(1.0, 0.7)), seg(q, vec2(1.0, 0.7), vec2(1.0, -0.7))), min(seg(q, vec2(-1.0, 0.7), vec2(1.0, -0.7)), seg(q, vec2(0.8, 0.7), vec2(0.8, 0.5))));
    if (k == 1) return min(abs(length(q) - 0.8), min(seg(q, vec2(0.0), vec2(cos(t), sin(t)) * 0.8), min(seg(q, vec2(-1.0, 0.0), vec2(1.0, 0.0)), seg(q, vec2(0.0, -1.0), vec2(0.0, 1.0)))));
    if (k == 2) { float d = min(seg(q, vec2(-1.0, -0.9), vec2(-1.0, 0.8)), seg(q, vec2(-1.0, 0.8), vec2(1.0, 0.8)));
        float y = 0.8 - 1.5 * (q.x * 0.9) * (q.x * 0.9) - 0.0; return min(d, max(abs(q.y - y) / sqrt(1.0 + 8.0 * q.x * q.x), abs(q.x) - 0.95)); }
    float d = 9.0; vec2 V[8];
    for (int i = 0; i < 4; i++) { vec2 c = vec2(i == 1 || i == 2 ? 0.55 : -0.55, i >= 2 ? 0.55 : -0.55); V[i] = c + vec2(-0.25, 0.2); V[i + 4] = c + vec2(0.25, -0.2); }
    for (int i = 0; i < 4; i++) d = min(d, min(seg(q, V[i], V[(i + 1) % 4]), min(seg(q, V[i + 4], V[(i + 1) % 4 + 4]), seg(q, V[i], V[i + 4]))));
    return d;
}
vec3 effect(vec2 uv) {
    vec2 p = uv * vec2(aspect(), 1.0), centre = vec2(p_center_x * aspect(), p_center_y);
    float k = p_appear > 0.0 ? sat(u_time / p_appear) : 1.0, line = 0.0, glow = 0.0;
    for (int i = 0; i < p_count; i++) {
        float f = float(i); vec2 h = hash22(vec2(f, 12.0)); float depth = 0.55 + 0.45 * hash11(f + 2.0);
        if (hash11(f + 9.0) > k) continue;
        vec2 c = vec2(fract(h.x + t_speed * 0.015 * (h.y - 0.5)) * aspect(), fract(h.y - t_speed * 0.05 * depth));
        float s = 0.03 * p_size * depth; vec2 q = p - c;
        if (dot(q, q) > s * s * 16.0 || length(c - centre) < p_radius) continue;
        q = rot((h.x - 0.5) * 0.6 + 0.1 * sin(u_time + f)) * q / s;
        float d;
        if (i % 5 == 0) d = min(min(glyph(q + vec2(1.4, 0.0), int(hash11(f) * 10.0)), glyph(q, 10 + int(hash11(f + 1.0) * 3.0))), glyph(q - vec2(1.4, 0.0), int(hash11(f + 3.0) * 10.0)));
        else d = glyph(q, int(hash11(f + 4.0) * 19.0));
        line = max(line, sat((0.085 - d) * s * u_res.y + 0.4) * (0.5 + 0.5 * depth));
        glow += gl(d, 0.4) * depth * 0.5;
    }
    for (int i = 0; i < 4; i++) {
        if (float(i) >= p_diagrams * 4.0) break;
        vec2 at = vec2(i % 2 == 0 ? 0.13 : 0.87, i < 2 ? 0.22 : 0.77);
        vec2 c = vec2(at.x * aspect(), at.y + 0.012 * sin(u_time * 0.7 + float(i) * 2.0));
        float s = 0.1 * p_size * sat(k * 2.0 - 0.3 * float(i)); vec2 q = p - c;
        if (s < 0.002 || dot(q, q) > s * s * 3.0 || length(c - centre) < p_radius) continue;
        float d = diagram(q / s, (i * 3 + 2) % 4, u_time);
        line = max(line, sat((0.0017 - d * s) * u_res.y + 0.4)); glow += gl(d, 0.1) * 0.4;
    }
    vec3 col = tex(uv) * (1.0 - 0.25 * sat(line * 0.5 + glow * 0.5));
    col = mix(col, p_color, line);
    return screen(col, p_color * glow * p_glow_amount * 0.45);
}
