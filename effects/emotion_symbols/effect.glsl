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

float shape(vec2 q, float t) {
    float d = 1e3;
    if (p_symbol == 0) { vec2 w = abs(q * (1.0 + 0.12 * pow(abs(sin(t * 5.0)), 4.0)));
        d = max(abs(length(w - vec2(0.98)) - 0.74) - 0.13, max(w.x - 0.95, w.y - 0.95)); }
    else if (p_symbol == 1) { float y = 0.3 - (q.y - 0.25 * fract(t * 0.7)); vec2 w = vec2(abs(q.x), y);   // a drop: round below, pointed on top
        float r1 = 0.52, r2 = 0.03, h = 1.25, b_ = (r1 - r2) / h, a_ = sqrt(1.0 - b_ * b_), k = dot(w, vec2(-b_, a_));
        d = k < 0.0 ? length(w) - r1 : k > a_ * h ? length(w - vec2(0.0, h)) - r2 : dot(w, vec2(a_, b_)) - r1; }
    else if (p_symbol == 2) for (int i = 0; i < 3; i++) { float f = float(i), k = fract(t * 0.5 + f / 3.0);
        vec2 c = vec2((f - 1.0) * 0.8 + 0.15 * sin(t * 2.0 + f), 0.7 - k * 1.7); float s = 0.52 * sin(k * PI) + 0.001; d = min(d, sd_heart((q - c) / s) * s); }
    else if (p_symbol == 3) { vec2 w = rot(sin(t * 3.0) * 0.12) * q; vec2 c = w - vec2(0.0, -0.38); float a = atan(c.x, -c.y);
        float hook = abs(length(c) - 0.45) - 0.15; if (a > 2.6 || a < -1.9) hook = 1e3;
        d = min(min(hook, seg(w, vec2(0.23, 0.0), vec2(0.0, 0.3)) - 0.15), min(seg(w, vec2(0.0, 0.3), vec2(0.0, 0.42)) - 0.15, length(w - vec2(0.0, 0.88)) - 0.18)); }
    else if (p_symbol == 4) { vec2 w = q * (1.0 - 0.1 * sin(t * 12.0));
        float a = max(seg(w, vec2(0.0, -0.8), vec2(0.0, 0.3)) - mix(0.24, 0.09, sat((w.y + 0.8) / 1.1)), -1.0);
        d = min(a, length(w - vec2(0.0, 0.78)) - 0.2); }
    else if (p_symbol == 5) for (int i = 0; i < 3; i++) { float k = fract(t * 0.33 + float(i) / 3.0);
        vec2 c = vec2(-0.6 + k * 1.5 + 0.15 * sin(k * 9.0), 0.8 - k * 1.8); float s = 0.16 + 0.3 * k;
        vec2 w = (q - c) / s;
        float z = min(min(seg(w, vec2(-0.6, -0.7), vec2(0.6, -0.7)), seg(w, vec2(0.6, -0.7), vec2(-0.6, 0.7))), seg(w, vec2(-0.6, 0.7), vec2(0.6, 0.7))) - 0.2;
        d = min(d, z * s + smoothstep(0.75, 1.0, k)); }
    else if (p_symbol == 6) for (int i = 0; i < 3; i++) { float f = float(i), k = fract(t * 0.4 + f / 3.0);
        vec2 c = vec2((f - 1.0) * 0.85, 0.5 - k * 1.3 + 0.12 * sin(t * 4.0 + f * 2.0)); float s = 0.42 * smoothstep(0.0, 0.2, k) * smoothstep(1.0, 0.8, k) + 0.001;
        vec2 w = (q - c) / s;
        float n = min(length((w - vec2(-0.35, 0.6)) * vec2(0.8, 1.1)) - 0.38, seg(w, vec2(-0.02, 0.55), vec2(-0.02, -0.8)) - 0.09);
        n = min(n, seg(w, vec2(-0.02, -0.8), vec2(0.55, -0.35)) - 0.13); d = min(d, n * s); }
    else if (p_symbol == 13) for (int i = 0; i < 2; i++) { float s_ = i == 0 ? -1.0 : 1.0, k = fract(t * 0.9 + float(i) * 0.3);
        vec2 c = vec2(s_ * (0.5 + k * 0.7), 0.3 - k * 0.6); float g = 0.2 + 0.28 * k; float puff = min(length(q - c) - g, min(length(q - c - vec2(s_ * g, g * 0.3)) - g * 0.7, length(q - c - vec2(s_ * g * 0.3, -g * 0.8)) - g * 0.65)); d = min(d, puff + smoothstep(0.8, 1.0, k)); }
    else if (p_symbol == 14) for (int i = 0; i < 4; i++) { float f = float(i); vec2 c = vec2(cos(f * 1.7 + 0.3) * 0.85, sin(f * 2.3) * 0.65 + 0.05 * sin(t * 3.0 + f)); float s_ = 0.3 + 0.14 * sin(f * 3.0 + 1.0);
        vec2 w = rot(t * (0.8 + 0.2 * f)) * (q - c); float bloom = 1.0; for (int j = 0; j < 5; j++) { float an = float(j) * TAU / 5.0; bloom = min(bloom, length(w - vec2(cos(an), sin(an)) * s_ * 0.6) - s_ * 0.45); }
        d = min(d, max(bloom, s_ * 0.24 - length(w))); }
    else if (p_symbol == 15) for (int i = -1; i <= 1; i += 2) { vec2 w = rot(float(i) * 0.14) * (q - vec2(float(i) * 0.36, 0.05 * sin(t * 12.0)));
        d = min(d, min(seg(w, vec2(0.0, -0.75), vec2(0.0, 0.25)) - mix(0.2, 0.08, sat((w.y + 0.75))), length(w - vec2(0.0, 0.7)) - 0.17)); }
    else if (p_symbol == 16) { vec2 w = q - vec2(0.48, 0.0); float a_ = atan(w.x, -w.y + 0.38); vec2 c = w - vec2(0.0, -0.38); float hook = abs(length(c) - 0.36) - 0.12; if (atan(c.x, -c.y) < -1.9 || atan(c.x, -c.y) > 2.6) hook = 1e3;
        d = min(min(hook, seg(w, vec2(0.18, -0.06), vec2(0.0, 0.3)) - 0.12), length(w - vec2(0.0, 0.72)) - 0.15);
        vec2 z = q + vec2(0.48, 0.0); d = min(d, min(seg(z, vec2(0.0, -0.75), vec2(0.0, 0.25)) - 0.15, length(z - vec2(0.0, 0.7)) - 0.17)); }
    else if (p_symbol == 17) { float big = 0.35 + 0.45 * (0.5 + 0.5 * sin(t * 2.2)); vec2 c = vec2(0.1 + big * 0.55, big * 0.35);
        d = max(length(q - c) - big, -(length(q - c + vec2(big * 0.35, big * 0.35)) - big * 0.22)); d = min(d, max(length(q - c * 0.5) - big * 0.3, q.x - c.x)); }
    else if (p_symbol == 18) { float k = fract(t * 0.3); vec2 c = q - vec2(sin(t * 3.0 + q.y * 4.0) * 0.14 * sat(0.6 - q.y), 0.3 - k * 0.8);
        d = min(length((c - vec2(0.0, -0.35)) * vec2(1.0, 1.1)) - 0.46, max(abs(c.x) - 0.34 * sat(1.0 - (c.y + 0.3) / 1.1), abs(c.y - 0.2) - 0.55));
        d = max(d, -min(length(vec2(abs(c.x) - 0.18, c.y + 0.4)) - 0.08, length((c - vec2(0.0, -0.14)) * vec2(1.4, 1.0)) - 0.11)); d += smoothstep(0.8, 1.0, k); }
    else if (p_symbol == 19) { float n_ = fbm(vec2(q.x * 3.0, q.y * 2.0 + t * 4.0)) - 0.5; vec2 w = q + vec2(n_ * 0.45 * sat(0.6 - q.y), 0.0);
        d = min(length((w - vec2(0.0, 0.35)) * vec2(1.0, 1.1)) - 0.55, max(abs(w.x) - 0.55 * sat((w.y + 1.0) / 1.35), abs(w.y + 0.32) - 0.68)); d = max(d, -(length((w - vec2(0.0, 0.5)) * vec2(1.5, 1.0)) - 0.25)); }
    else if (p_symbol == 20) { vec2 w = abs(rot(PI * 0.25) * q); d = max(min(w.x, w.y) - 0.2, max(w.x, w.y) - 0.95); }
    else if (p_symbol == 21) d = min(seg(q, vec2(-0.75, 0.05), vec2(-0.2, 0.55)), seg(q, vec2(-0.2, 0.55), vec2(0.8, -0.6))) - 0.19;
    else if (p_symbol == 8) { float bulb = length(q - vec2(0.0, -0.25)) - 0.55, neck = max(abs(q.x) - 0.24, abs(q.y - 0.37) - 0.17);
        d = min(bulb, neck); d = min(d, max(abs(q.x) - 0.22, abs(q.y - 0.72) - 0.1));
        for (int i = 0; i < 7; i++) { float a = -PI * 0.5 + (float(i) - 3.0) * 0.55; vec2 dir = vec2(cos(a), sin(a)), c = vec2(0.0, -0.25);
            float on = 0.8 + 0.2 * sin(t * 8.0 + float(i)); d = min(d, seg(q, c + dir * 0.78, c + dir * (0.78 + 0.3 * on)) - 0.055); } }
    else if (p_symbol == 9) { float apart = 0.16 * smoothstep(0.0, 1.0, sat(sin(t * 2.0) * 2.0));
        for (float side = -1.0; side < 2.0; side += 2.0) {      // each half moves on its own: nothing between them
            vec2 w = rot(side * apart) * (q - vec2(side * apart * 1.4, 0.0));
            float zig = abs(fract(w.y * 1.7) - 0.5) * 0.4 - 0.1;
            d = min(d, max(sd_heart(w * 0.85) * 1.1, 0.035 - side * (w.x - zig))); } }
    else if (p_symbol == 10) for (int i = 0; i < 3; i++) { float f = float(i), k = fract(t * 0.6);
        d = min(d, length(q - vec2((f - 1.0) * 0.75, 0.0)) - 0.24 * smoothstep(f * 0.2, f * 0.2 + 0.1, k)); }
    else if (p_symbol == 11) for (int i = 0; i < 4; i++) { float f = float(i);
        vec2 c = vec2(cos(f * 2.3 + 0.4), sin(f * 2.3 + 0.4)) * (i == 0 ? 0.0 : 0.85); float s = (i == 0 ? 0.85 : 0.4) * (0.65 + 0.35 * sin(t * 5.0 + f * 1.9));
        vec2 w = abs(q - c) / max(s, 0.01); d = min(d, (pow(pow(w.x, 0.6) + pow(w.y, 0.6), 1.0 / 0.6) - 1.0) * s * 0.5); }
    else if (p_symbol == 12) { float head = length((q - vec2(0.0, -0.15)) * vec2(0.95, 1.05)) - 0.72; d = min(head, max(abs(q.x) - 0.38, abs(q.y - 0.55) - 0.3));
        for (int i = -1; i <= 1; i += 2) d = max(d, 0.22 - length(q - vec2(float(i) * 0.3, -0.1)));
        d = max(d, 0.1 - length(q - vec2(0.0, 0.22))); d = max(d, -max(abs(abs(q.x) - 0.12) - 0.035, abs(q.y - 0.72) - 0.16)); }
    else for (int i = 0; i < 4; i++) { float a = t * 2.5 + float(i) * PI * 0.5; vec2 c = vec2(cos(a) * 1.25, sin(a) * 0.4);
        float s = 0.3 + 0.08 * sin(a); d = min(d, star_sd(rot(t * 2.0 + float(i)) * (q - c), 5.0, s, s * 0.46)); }
    return d;
}
vec3 effect(vec2 uv) {
    float k = p_pop > 0.0 ? sat(u_time / p_pop) : 1.0;
    float s = p_radius * (k + 0.35 * sin(k * PI)); vec3 col = tex(uv);
    vec2 q = rel(uv, vec2(p_center_x, p_center_y)) / max(s, 1e-4);
    if (s < 1e-3 || dot(q, q) > 9.0) return col;
    float d = shape(q, u_time * p_speed) * s, w = p_radius * 0.11 * p_outline;
    col *= 1.0 - 0.25 * sat(1.0 - (shape(q - vec2(0.08, 0.12), u_time * p_speed) * s) / (w + 0.004));
    col = mix(col, p_edge, ink(d - w) * step(0.001, p_outline));
    vec3 fill = p_color * (1.08 - 0.22 * sat(q.y * 0.5 + 0.5));
    return mix(col, fill, ink(d));
}
