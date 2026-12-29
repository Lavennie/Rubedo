float smin(float a, float b, float k) { float h = sat(0.5 + 0.5 * (b - a) / k); return mix(b, a, h) - k * h * (1.0 - h); }
// distance to the goo hanging from the top edge (p in units of picture height)
float goo(vec2 p, float t, float side) {
    float A = aspect(), base = p_amount * 0.24;
    float d = p.y - base - 0.018 * sin(p.x * 9.0 + t * 0.7 + side * 2.0) - 0.012 * sin(p.x * 23.0 - t * 0.5);
    int n = p_drips; float step_ = A / float(n); int near = int(floor(p.x / step_));
    for (int k = -2; k <= 2; k++) {
        int i = near + k; if (i < -1 || i > n) continue;
        vec2 h = hash22(vec2(float(i) + side * 57.0, 9.0)), h2 = hash22(vec2(float(i) + side * 57.0, 31.0));
        float c = (float(i) + 0.2 + 0.6 * h.x) * step_, w = min(0.014 + 0.026 * h.y, step_ * 0.45);
        float tip = base + p_amount * (0.05 + 0.5 * h2.x * h2.x) + 0.02 * sin(t * (0.6 + h2.y) + h.x * 6.28);
        float neck = c_seg(p, vec2(c, 0.0), vec2(c, tip)) - w * mix(0.85, 0.5, sat((p.y - base) / max(tip - base, 0.01)));
        float bulb = length((p - vec2(c, tip)) * vec2(1.0, 0.9)) - w;
        d = smin(d, smin(neck, bulb, w * 0.9), 0.045);
        if (h2.y > 0.55) {                                                   // a drop lets go and falls
            float f = fract(t * (0.11 + 0.09 * h.y) + h2.x), y = tip + f * f * 0.8;
            float r = w * 0.66 * (1.0 - smoothstep(0.75, 1.0, f)) * smoothstep(0.0, 0.08, f);
            if (r > 0.001) { vec2 q = p - vec2(c, y); q.y *= q.y < 0.0 ? 1.0 - 0.45 * sat(f * 2.0) : 1.0; d = smin(d, length(q) - r, 0.022); }
        }
    }
    return d;
}
float goo_field(vec2 uv, float t) {
    vec2 p = vec2(uv.x * aspect(), uv.y);
    float d = 1e3;
    if (p_from != 1) d = goo(p, t, 0.0);
    if (p_from != 0) d = min(d, goo(vec2(p.x, 1.0 - p.y), t, 1.0));
    return d;
}
vec3 effect(vec2 uv) {
    float t = t_speed * TAU, px = 1.0 / u_res.y;
    float d = goo_field(uv, t);
    float e = 0.004, A = aspect();
    vec3 base = vec3[10](vec3(96,214,46), vec3(170,132,238), vec3(245,96,172), vec3(54,160,244), p_custom * 255.0,
                         vec3(240,164,24), vec3(104,56,32), vec3(196,14,30), vec3(30,26,38), vec3(236,236,244))[p_color] / 255.0;
    vec3 back = tex(uv);
    back *= 1.0 - 0.35 * sat(1.0 - goo_field(uv - vec2(0.008 / A, 0.016), t) / 0.014) * step(0.0, d);
    if (d > px) return back;
    vec2 g = vec2(goo_field(uv + vec2(e / A, 0.0), t) - goo_field(uv - vec2(e / A, 0.0), t),
                  goo_field(uv + vec2(0.0, e), t) - goo_field(uv - vec2(0.0, e), t)) / (2.0 * e);
    g = g / max(length(g), 1e-4);
    float k = sat(-d / (p_look == 2 ? 0.012 : 0.032)), z = sqrt(max(0.0, k * (2.0 - k)));       // rounded edge
    vec3 nor = normalize(vec3(g * (1.0 - k), z + 0.02));
    if (p_look != 2) nor = normalize(nor + vec3(noise(vec2(uv.x * A, uv.y) * 14.0 + t * 0.2) - 0.5, noise(vec2(uv.x * A, uv.y) * 14.0 + 7.0) - 0.5, 0.0) * 0.22);
    vec3 light = normalize(vec3(-0.45, -0.65, 0.62)), half_ = normalize(light + vec3(0.0, 0.0, 1.0));
    float dif = sat(dot(nor, light));
    float spec = (pow(sat(dot(nor, half_)), 60.0) * 1.1 + pow(sat(dot(nor, normalize(vec3(0.55, 0.3, 0.75)))), 30.0) * 0.25) * p_shine;
    if (p_look == 2) spec *= 0.35;
    vec3 c = base * (0.55 + 0.6 * dif) * (0.82 + 0.18 * z) + base * 0.22 * pow(1.0 - z, 2.0);
    float alpha = 0.98;
    if (p_look == 1) { c = mix(tex(uv - nor.xy * 0.035) * (0.45 + 0.75 * base), c, 0.3 + 0.45 * (1.0 - z)); }
    if (p_look == 5) {
        vec2 q = vec2(uv.x * A, uv.y);
        vec3 neb = mix(vec3(0.07, 0.03, 0.18), base, sat(fbm(q * 4.0 + vec2(t * 0.08, 0.0)) * 1.8 - 0.55));
        vec2 cell = floor(q * 38.0), f = fract(q * 38.0) - 0.5 - (hash22(cell) - 0.5) * 0.6;
        float star = step(0.82, hash11(dot(cell, vec2(13.7, 91.3)))) * exp(-dot(f, f) * 70.0) * (0.6 + 0.4 * sin(t * 3.0 + cell.x * 5.0 + cell.y));
        c = neb + star * 1.3 + base * 0.6 * pow(1.0 - z, 2.0);
    }
    c += spec;
    if (p_look == 3 && k > 0.55) {                                            // sprinkles
        vec2 q = vec2(uv.x * A, uv.y) * 26.0; vec2 cell = floor(q), h = hash22(cell + 3.0);
        vec2 f = rot(h.x * PI) * (fract(q) - 0.5 - (h - 0.5) * 0.35);
        float s = c_seg(f, vec2(-0.2, 0.0), vec2(0.2, 0.0)) - 0.09;
        if (h.y > 0.35) c = mix(c, hsv2rgb(vec3(hash11(dot(cell, vec2(7.0, 57.0))), 0.6, 1.0)) * (0.85 + 0.25 * step(f.y, 0.0)), sat(0.5 - s / (px * 26.0)));
    }
    c = mix(c, base * 0.3, sat(1.0 - (-d) / (p_look == 2 ? 0.0035 : 0.0028)) * 0.8);
    if (p_look == 4) {                                                        // little faces on the goo
        float step_ = A / float(p_drips); float side = p_from == 1 || (p_from == 2 && uv.y > 0.5) ? 1.0 : 0.0;
        vec2 p = vec2(uv.x * A, side > 0.5 ? 1.0 - uv.y : uv.y);
        int i = int(floor(p.x / step_));
        vec2 h = hash22(vec2(float(i) + side * 57.0, 9.0)), h2 = hash22(vec2(float(i) + side * 57.0, 31.0));
        float cx = (float(i) + 0.2 + 0.6 * h.x) * step_, w = min(0.014 + 0.026 * h.y, step_ * 0.45);
        float tip = p_amount * 0.24 + p_amount * (0.05 + 0.5 * h2.x * h2.x) + 0.02 * sin(t * (0.6 + h2.y) + h.x * 6.28);
        vec2 q = (p - vec2(cx, tip)) / w; if (side > 0.5) q.y = -q.y;
        float blink = smoothstep(0.93, 0.97, sin(t * 0.9 + h.y * 30.0)) ;
        float eye = c_ell(vec2(abs(q.x) - 0.36, q.y + 0.05), vec2(0.15, mix(0.2, 0.03, blink)));
        float mouth = max(abs(length(q - vec2(0.0, 0.2)) - 0.18) - 0.06, 0.24 - q.y);
        float ink = sat(0.5 - min(eye, mouth) * w / px);
        c = mix(c, vec3(0.08, 0.03, 0.1), ink);
        c = mix(c, vec3(1.0), sat(0.5 - (length(vec2(abs(q.x) - 0.31, q.y + 0.12)) - 0.055) * w / px) * (1.0 - blink));
        c = mix(c, vec3(1.0, 0.4, 0.55), 0.5 * exp(-dot(vec2(abs(q.x) - 0.62, q.y - 0.22), vec2(abs(q.x) - 0.62, q.y - 0.22)) * 40.0));
    }
    return mix(back, sat(c), alpha * sat(0.5 - d / px));
}
