vec4 animal(vec2 q, float px, float t, int k) {
    vec4 a = vec4(0.0); float lw = 0.04; vec3 A = p_color, B = p_color2; vec2 m = vec2(abs(q.x), q.y);
    vec2 face = vec2(0.0, -0.18); float fs = 0.62; bool muzzle = false;
    float wag = sin(t * 6.0) * 0.18;
    if (k <= 6 || k == 16 || k == 17 || k == 20) {                       // sitting four-legged friends
        if (k == 0 || k == 1 || k == 2 || k == 3) { vec2 z = rot(wag * 0.6) * (q - vec2(0.45, 0.72)); float tail = k == 0 ? max(abs(length(z - vec2(0.38, -0.18)) - 0.42) - 0.11, -z.y - 0.45 + z.x * 0.2) : c_ell(rot(0.75) * (z - vec2(0.45, -0.2)), vec2(k == 1 ? 0.16 : 0.26, 0.52));
            part(a, tail, A, px, lw); if (k >= 2) paint(a, max(tail, length(z - vec2(0.72, -0.5)) - 0.26), B, px); }
        if (k == 4) part(a, length(q - vec2(0.55, 0.72)) - 0.2, vec3(1.0), px, lw);
        if (k == 4) { part(a, c_ell(rot(-0.16) * (m - vec2(0.34, -1.12)), vec2(0.2, 0.62)), A, px, lw); paint(a, c_ell(rot(-0.16) * (m - vec2(0.34, -1.1)), vec2(0.09, 0.45)), B, px); }
        part(a, c_ell(q - vec2(0.0, 0.55), vec2(0.6, 0.5)), k == 6 ? B : A, px, lw);
        paint(a, c_ell(q - vec2(0.0, 0.66), vec2(0.34, 0.3)), k == 6 || k == 21 ? A : mix(B, A, k == 16 || k == 20 ? 0.0 : 0.05), px);
        part(a, c_ell(m - vec2(0.3, 0.98), vec2(0.2, 0.13)), k == 6 ? B : A, px, lw);
        if (k == 0 || k == 2 || k == 3) { float tall = k == 0 ? 0.0 : 0.16; part(a, c_tri(m, vec2(0.18, -0.72), vec2(0.72 + tall * 0.4, -1.12 - tall), vec2(0.82, -0.28)), A, px, lw); paint(a, c_tri(m, vec2(0.36, -0.66), vec2(0.66 + tall * 0.3, -0.94 - tall), vec2(0.71, -0.42)), k == 0 ? vec3(1.0, 0.65, 0.7) : B, px); }
        if (k == 5 || k == 6) part(a, length(m - vec2(0.62, -0.76)) - 0.27, k == 6 ? B : A, px, lw);
        if (k == 5) paint(a, length(m - vec2(0.62, -0.76)) - 0.14, B, px);
        if (k == 17) { part(a, length(m - vec2(0.68, -0.72)) - 0.38, A, px, lw); paint(a, length(m - vec2(0.68, -0.72)) - 0.24, B, px); paint(a, max(abs(length(q - vec2(0.85, 0.72)) - 0.35) - 0.028, -q.y + 0.7), B * 0.9, px); }
        if (k == 20 || k == 16) { part(a, c_tri(m, vec2(0.3, -0.75), vec2(0.72, -0.98), vec2(0.74, -0.42)), A, px, lw); paint(a, c_tri(m, vec2(0.45, -0.72), vec2(0.66, -0.85), vec2(0.66, -0.55)), B, px); }
        float head = c_ell(q - vec2(0.0, -0.18), vec2(0.86, k == 5 || k == 6 ? 0.76 : 0.72)); part(a, head, A, px, lw);
        if (k == 6) paint(a, c_ell(rot(0.6) * (m - vec2(0.36, -0.17)), vec2(0.2, 0.27)), B, px);
        if (k == 1) part(a, c_ell(rot(0.32) * (m - vec2(0.82, -0.22)), vec2(0.22, 0.5)), A * 0.68, px, lw);
        if (k == 2 || k == 3) paint(a, max(head + 0.02, -(q.y + 0.12 - 0.3 * m.x + 0.32 * exp(-m.x * 9.0))), B, px);
        if (k == 1 || k == 0 || k == 20) muzzle = true;
        if (muzzle) paint(a, c_ell(q - vec2(0.0, 0.14), vec2(0.34, 0.24)), B, px);
        if (k == 0) for (int i = 0; i < 2; i++) paint(a, c_seg(m, vec2(0.62, 0.05 + 0.1 * float(i)), vec2(1.08, -0.02 + 0.17 * float(i))) - 0.014, vec3(0.2), px);
        if (k == 16) { part(a, c_ell(q - vec2(0.0, 0.12), vec2(0.27, 0.19)), B, px, lw); paint(a, length(vec2(abs(q.x) - 0.09, q.y - 0.12)) - 0.045, A * 0.45, px); }
    } else if (k == 7) {
        part(a, c_ell(m - vec2(0.62, 0.72), vec2(0.34, 0.22)), A, px, lw); part(a, c_ell(q - vec2(0.0, 0.25), vec2(0.9, 0.66)), A, px, lw); paint(a, c_ell(q - vec2(0.0, 0.5), vec2(0.6, 0.36)), B, px);
        part(a, length(m - vec2(0.42, -0.36)) - 0.29, A, px, lw); part(a, c_ell(m - vec2(0.3, 0.86), vec2(0.22, 0.1)), A, px, lw); face = vec2(0.0, -0.3); fs = 0.78;
    } else if (k == 8 || k == 9 || k == 18 || k == 22) {
        if (k == 9 || k == 22) { vec2 z = rot(0.5 + wag) * (m - vec2(0.72, 0.1)); part(a, c_ell(z - vec2(0.2, 0.08), vec2(0.36, 0.18)), A * 0.9, px, lw); }
        if (k == 8) part(a, c_ell(rot(-0.5 - wag * 0.4) * (m - vec2(0.82, 0.32)), vec2(0.16, 0.48)), A, px, lw);
        if (k == 18) { part(a, c_tri(m, vec2(0.25, -0.75), vec2(0.82, -1.12), vec2(0.86, -0.4)), A, px, lw); }
        part(a, c_ell(m - vec2(0.3, 0.98), vec2(0.2, 0.09)), vec3(1.0, 0.65, 0.15), px, lw);
        part(a, c_ell(q - vec2(0.0, 0.1), vec2(k == 22 ? 0.82 : 0.82, 0.92)), A, px, lw);
        if (k == 8) paint(a, min(c_ell(q - vec2(0.0, 0.34), vec2(0.6, 0.62)), length(m - vec2(0.27, -0.18)) - 0.34), B, px);
        else paint(a, c_ell(q - vec2(0.0, 0.52), vec2(0.5, 0.42)), k == 22 ? mix(A, vec3(1.0), 0.45) : B, px);
        if (k == 18) { paint(a, length(m - vec2(0.33, -0.2)) - 0.34, B, px); for (int i = 0; i < 3; i++) paint(a, abs(length(q - vec2((float(i) - 1.0) * 0.26, 0.42 + 0.12 * float(i == 1))) - 0.13) - 0.018, A * 0.75, px); }
        if (k == 9) for (int i = -1; i <= 1; i++) part(a, c_ell(rot(float(i) * 0.4) * (q - vec2(float(i) * 0.13, -0.92)), vec2(0.07, 0.18)), A, px, lw * 0.6);
        if (k == 22) part(a, c_ell(q - vec2(0.0, 0.1), vec2(0.32, 0.14)), B, px, lw); else part(a, c_tri(q, vec2(-0.13, 0.04), vec2(0.13, 0.04), vec2(0.0, 0.23)), vec3(1.0, 0.7, 0.15), px, lw * 0.7);
        face = vec2(0.0, -0.2); fs = 0.62;
    } else if (k == 10) {
        vec2 z = rot(wag * 0.7) * (q - vec2(0.85, 0.1)); part(a, min(c_ell(rot(-0.5) * (z - vec2(0.42, -0.42)), vec2(0.36, 0.15)), c_ell(rot(0.7) * (z - vec2(0.12, -0.52)), vec2(0.15, 0.3))), A, px, lw);
        float body = c_ell(q - vec2(-0.08, 0.28), vec2(1.08, 0.72)); part(a, body, A, px, lw); paint(a, max(body + 0.03, 0.52 - q.y + 0.1 * q.x), B, px);
        for (int i = 0; i < 6; i++) paint(a, max(body + 0.05, c_seg(q, vec2(-0.75 + float(i) * 0.24, 0.62), vec2(-0.68 + float(i) * 0.22, 0.98)) - 0.012), A * 0.8, px);
        float up = fract(t * 0.45); for (int i = -1; i <= 1; i++) paint(a, length(q - vec2(-0.15 + float(i) * 0.3 * up, -0.55 - up * 0.6 + abs(float(i)) * 0.2 * up)) - 0.08 * (1.0 - up), vec3(0.75, 0.92, 1.0), px);
        part(a, c_ell(rot(0.6 + wag) * (q - vec2(0.05, 0.62)), vec2(0.3, 0.13)), A * 0.85, px, lw); face = vec2(-0.3, 0.18); fs = 0.55;
    } else if (k == 11) {
        float d = c_ell(q - vec2(0.0, 0.72), vec2(0.86, 0.28)); part(a, d, A, px, lw); part(a, c_ell(q - vec2(0.0, 0.42), vec2(0.66, 0.25)), A, px, lw);
        float sway = sin(t * 2.2) * 0.1; part(a, c_seg(q, vec2(0.05, 0.36), vec2(sway, -0.3)) - 0.24, A, px, lw); paint(a, c_seg(q, vec2(0.05, 0.36), vec2(sway, -0.2)) - 0.11, B, px);
        float flick = step(0.6, fract(t * 1.3)); paint(a, flick > 0.5 ? min(c_seg(q, vec2(sway, -0.2), vec2(sway, 0.14)), min(c_seg(q, vec2(sway, 0.14), vec2(sway - 0.09, 0.26)), c_seg(q, vec2(sway, 0.14), vec2(sway + 0.09, 0.26)))) - 0.025 : 1.0, vec3(0.9, 0.15, 0.25), px);
        part(a, c_ell(q - vec2(sway, -0.48), vec2(0.56, 0.45)), A, px, lw); for (int i = 0; i < 4; i++) paint(a, length(q - vec2(-0.6 + float(i) * 0.4, 0.72)) - 0.07, B, px);
        face = vec2(sway, -0.52); fs = 0.5;
    } else if (k == 12) {
        for (int i = -3; i <= 3; i++) { float fi = float(i), s = sin(t * 3.0 + fi * 1.3); vec2 e = vec2(fi * 0.34, 0.92 + 0.08 * s); part(a, min(c_seg(q, vec2(fi * 0.18, 0.2), e) - 0.14, c_seg(q, e, e + vec2(s * 0.18, -0.08)) - 0.1), A, px, lw); }
        part(a, c_ell(q - vec2(0.0, -0.18), vec2(0.82, 0.76)), A, px, lw); paint(a, c_ell(rot(0.6) * (q - vec2(-0.36, -0.58)), vec2(0.2, 0.1)), B, px); face = vec2(0.0, -0.06); fs = 0.66;
    } else if (k == 13) {
        float flap = sin(t * 5.0) * 0.2; vec2 w = rot(flap) * (m - vec2(0.55, 0.3)); part(a, max(c_tri(w, vec2(0.0, 0.1), vec2(0.85, -0.6), vec2(0.7, 0.3)), -(length(w - vec2(0.72, 0.36)) - 0.24)), B, px, lw);
        part(a, c_ell(rot(wag) * (q - vec2(0.62, 0.8)), vec2(0.44, 0.14)), A, px, lw); part(a, c_ell(q - vec2(0.0, 0.52), vec2(0.52, 0.48)), A, px, lw); paint(a, c_ell(q - vec2(0.0, 0.6), vec2(0.3, 0.34)), B, px);
        part(a, c_tri(m, vec2(0.22, -0.72), vec2(0.62, -1.22), vec2(0.58, -0.52)), B, px, lw); part(a, c_ell(m - vec2(0.3, 0.97), vec2(0.2, 0.12)), A, px, lw);
        part(a, c_ell(q - vec2(0.0, -0.18), vec2(0.82, 0.68)), A, px, lw); part(a, c_ell(q - vec2(0.0, 0.14), vec2(0.42, 0.25)), mix(A, vec3(1.0), 0.18), px, lw);
        paint(a, length(vec2(abs(q.x) - 0.13, q.y - 0.02)) - 0.04, A * 0.4, px); face = vec2(0.0, -0.3); fs = 0.62;
    } else if (k == 14) {
        float flap = sin(t * 9.0) * 0.3; vec2 w = rot(flap) * (m - vec2(0.45, 0.0)); float wing = max(c_ell(w - vec2(0.55, -0.05), vec2(0.66, 0.4)), -min(length(w - vec2(0.3, 0.4)) - 0.24, min(length(w - vec2(0.7, 0.4)) - 0.24, length(w - vec2(1.1, 0.32)) - 0.22)));
        part(a, wing, A, px, lw); part(a, c_tri(m, vec2(0.14, -0.5), vec2(0.52, -1.02), vec2(0.6, -0.26)), A, px, lw); part(a, length(q - vec2(0.0, 0.05)) - 0.66, A, px, lw); face = vec2(0.0, 0.0); fs = 0.56;
        paint(a, c_tri(q, vec2(-0.14, 0.28), vec2(-0.04, 0.28), vec2(-0.09, 0.4)), vec3(1.0), px);
    } else if (k == 15) {
        float wave_ = 0.1 * sin(q.x * 11.0 + t * 4.0); float d = min(c_ell(q - vec2(0.0, -0.12), vec2(0.74, 0.8)), max(max(abs(q.x) - 0.74, -q.y - 0.12), q.y - 0.8 - wave_));
        part(a, c_ell(rot(0.5 + wag) * (m - vec2(0.82, 0.14)), vec2(0.24, 0.13)), A, px, lw); part(a, d, A, px, lw); paint(a, max(d + 0.04, q.y - 0.5 - 0.3 * q.x), mix(A, B, 0.0), px);
        paint(a, max(d + 0.03, 0.55 - q.y + wave_), mix(A, B, 0.45), px); face = vec2(0.0, -0.18); fs = 0.66;
    } else if (k == 19) {
        vec2 z = rot(wag) * (q - vec2(0.72, 0.1)); part(a, max(c_tri(z, vec2(-0.05, 0.0), vec2(0.6, -0.5), vec2(0.6, 0.5)), -(length(z - vec2(0.68, 0.0)) - 0.24)), A, px, lw);
        part(a, c_ell(rot(0.4) * (q - vec2(0.0, -0.55)), vec2(0.28, 0.2)), A, px, lw); float body = c_ell(q - vec2(-0.12, 0.08), vec2(0.86, 0.62)); part(a, body, A, px, lw);
        paint(a, max(body + 0.03, 0.34 - q.y), B, px); part(a, c_ell(rot(0.3 + wag) * (q - vec2(0.12, 0.34)), vec2(0.25, 0.13)), B, px, lw); face = vec2(-0.36, 0.02); fs = 0.55;
    } else if (k == 21) {
        for (int i = 0; i < 2; i++) part(a, c_seg(m, vec2(0.28, 0.6), vec2(0.3, 1.02)) - 0.1, B, px, lw);
        float fluff = c_ell(q - vec2(0.0, 0.22), vec2(0.8, 0.62)); for (int i = 0; i < 11; i++) { float an = float(i) / 11.0 * TAU; fluff = min(fluff, length(q - vec2(0.0, 0.22) - vec2(cos(an) * 0.78, sin(an) * 0.58)) - 0.24); }
        part(a, fluff, A, px, lw); part(a, c_ell(rot(0.5) * (m - vec2(0.62, -0.28)), vec2(0.3, 0.14)), B, px, lw); part(a, c_ell(q - vec2(0.0, -0.14), vec2(0.52, 0.55)), mix(B, vec3(1.0, 0.86, 0.76), 0.88), px, lw);
        for (int i = -1; i <= 1; i++) part(a, length(q - vec2(float(i) * 0.26, -0.68 + abs(float(i)) * 0.08)) - 0.22, A, px, lw); face = vec2(0.0, -0.1); fs = 0.5;
    } else if (k == 24) {                                                // axolotl: feathery gills and a paddle tail
        vec2 z = rot(0.35 + wag) * (q - vec2(0.42, 0.72));
        part(a, c_ell(z - vec2(0.45, 0.0), vec2(0.6, 0.2)), A, px, lw); paint(a, c_ell(z - vec2(0.55, 0.0), vec2(0.42, 0.07)), B, px);
        for (int i = 0; i < 3; i++) {                                     // three gill stalks on each side
            float fi = float(i), sway = sin(t * 2.5 + fi * 1.4) * 0.07;
            vec2 from_ = vec2(0.66, -0.52 + fi * 0.28), to = vec2(1.16 - 0.04 * fi * fi, -0.9 + fi * 0.45 + sway);
            float gill = c_seg(m, from_, to) - 0.075;
            for (int n = 1; n <= 4; n++) { float f = float(n) / 4.6; vec2 at = mix(from_, to, f + 0.12), along = normalize(to - from_), side = vec2(-along.y, along.x);
                gill = min(gill, min(c_seg(m, at, at + (side + along * 0.5) * 0.14) - 0.035, c_seg(m, at, at - (side - along * 0.5) * 0.14) - 0.035)); }
            part(a, gill, B, px, lw * 0.7);
        }
        part(a, c_ell(q - vec2(0.0, 0.56), vec2(0.5, 0.46)), A, px, lw); paint(a, c_ell(q - vec2(0.0, 0.68), vec2(0.28, 0.27)), mix(A, vec3(1.0), 0.45), px);
        part(a, c_ell(rot(0.5) * (m - vec2(0.46, 0.6)), vec2(0.21, 0.1)), A, px, lw); part(a, c_ell(m - vec2(0.3, 0.98), vec2(0.19, 0.11)), A, px, lw);
        part(a, c_ell(q - vec2(0.0, -0.17), vec2(0.92, 0.66)), A, px, lw); face = vec2(0.0, -0.1); fs = 0.68;
        for (int i = 0; i < 3; i++) paint(a, length(q - vec2((float(i) - 1.0) * 0.17, -0.64 + 0.04 * float(i != 1))) - 0.035, B, px);
    } else {
        float peek = sin(t * 0.9) * 0.05; part(a, c_ell(m - vec2(0.7, 0.72), vec2(0.24, 0.17)), mix(A, vec3(0.9, 0.95, 0.6), 0.45), px, lw);
        part(a, max(c_ell(q - vec2(0.1, 0.48), vec2(0.86, 0.72)), q.y - 0.68), B, px, lw); for (int i = -1; i <= 1; i++) paint(a, abs(c_ell(q - vec2(0.1 + float(i) * 0.46, 0.34 + abs(float(i)) * 0.12), vec2(0.21, 0.19))) - 0.025, B * 0.65, px);
        part(a, c_ell(q - vec2(-0.55 - peek, 0.02), vec2(0.5, 0.45)), mix(A, vec3(0.9, 0.95, 0.6), 0.45), px, lw); face = vec2(-0.55 - peek, -0.04); fs = 0.45;
    }
    chibi_face(a, (q - face) / fs, p_emotion, t, px / fs);
    if (k == 0 || k == 1 || k == 2 || k == 3 || k == 5 || k == 6 || k == 17 || k == 20 || k == 4) paint(a, c_ell(q - face - vec2(0.0, 0.1), vec2(0.07, 0.05)), k == 4 || k == 17 ? vec3(1.0, 0.5, 0.6) : vec3(0.16, 0.08, 0.1), px);
    return a;
}
vec3 effect(vec2 uv) {
    float R = p_radius, px0 = 1.5 / u_res.y; vec2 p = uv * vec2(aspect(), 1.0); vec3 col = tex(uv);
    for (int i = 0; i < p_count; i++) {
        vec4 b = buddy(i, p_count, p_move, vec2(p_center_x * aspect(), p_center_y), R, u_time);
        vec2 q = (p - b.xy) / (R * b.zw);
        if (abs(q.x) > 2.4 || abs(q.y) > 2.2) continue;
        col *= 1.0 - 0.25 * sat(1.0 - c_ell((p - vec2(b.x, p_center_y + float(i % 2 * 2 - 1) * R * 0.25 * step(1.5, float(p_count)) + R * 1.1)) / R, vec2(0.8, 0.14)) * 6.0) * step(float(p_move), 1.5);
        vec4 a = animal(q, px0 / R, u_time + float(i) * 1.7, p_animal);
        col = col * (1.0 - a.a) + a.rgb;
    }
    return col;
}
