float smin_(float a, float b, float k) { float h = sat(0.5 + 0.5 * (b - a) / k); return mix(b, a, h) - k * h * (1.0 - h); }
void eye_patches(inout vec4 a, vec2 q, vec2 face, float fs, float px) {
    paint(a, length(vec2(abs(q.x - face.x) - 0.42 * fs, q.y - face.y)) - 0.25 * fs, vec3(1.0), px);
}
// a wing like a bat's, growing from `root` to the right
float bat_wing(vec2 w) {
    float d = c_tri(w, vec2(0.0, 0.05), vec2(1.2, -0.75), vec2(0.95, 0.35)) - 0.03;
    d = min(d, c_tri(w, vec2(0.0, 0.05), vec2(0.95, 0.35), vec2(0.15, 0.4)) - 0.03);
    return max(d, -min(length(w - vec2(1.22, -0.14)) - 0.3, min(length(w - vec2(0.82, 0.58)) - 0.3, length(w - vec2(0.3, 0.62)) - 0.24)));
}
// The fantasy creatures.
vec4 monster2(vec2 q, float px, float t, int k) {
    vec4 a = vec4(0.0); float lw = 0.04; vec3 A = p_color; vec2 m = vec2(abs(q.x), q.y); vec2 face = vec2(0.0); float fs = 0.6;
    float wag = sin(t * 5.0) * 0.12, sway = sin(t * 2.0);
    vec3 gold = vec3(1.0, 0.76, 0.2), white = vec3(0.98, 0.96, 0.92), dark = vec3(0.16, 0.1, 0.12), pale = mix(A, vec3(1.0), 0.6);
    if (k == 12) {                                                                       // carbuncle: a mouse-like beast, four ears, three tails
        for (int i = 0; i < 3; i++) { float fi = float(i), s = sin(t * 2.6 + fi * 1.7) * 0.11;
            vec2 end = vec2(1.34 - 0.2 * fi + s, -0.34 + 0.42 * fi);
            float tail = tube(q, vec2(0.3, 0.84), vec2(1.38 - 0.1 * fi, 1.16 - 0.16 * fi), end, 0.085, 0.045);
            tail = smin_(tail, c_ell(rot(0.45 + 0.2 * fi) * (q - end), vec2(0.15, 0.23)), 0.07);
            part(a, tail, A, px, lw); paint(a, max(tail + 0.04, length(q - end + vec2(0.02, 0.09)) - 0.17), pale, px); }
        part(a, c_ell(q - vec2(0.0, 0.62), vec2(0.45, 0.4)), A, px, lw); paint(a, c_ell(q - vec2(0.0, 0.69), vec2(0.27, 0.27)), pale, px);
        part(a, c_ell(m - vec2(0.27, 0.99), vec2(0.19, 0.11)), pale, px, lw);
        part(a, c_ell(m - vec2(0.17, 0.62), vec2(0.1, 0.13)), pale, px, lw * 0.8);
        float twitch = sin(t * 2.2) * 0.04;
        for (int i = 1; i >= 0; i--) {                                                     // four pointed ears, the lower pair first
            vec2 base = i == 0 ? vec2(0.4, -0.52) : vec2(0.56, -0.16);
            vec2 bend = i == 0 ? vec2(0.66, -0.92) : vec2(0.92, -0.32);
            vec2 tip = i == 0 ? vec2(0.82, -1.24 + twitch) : vec2(1.21, -0.27 - twitch);
            float ear = tube(m, base, bend, tip, i == 0 ? 0.33 : 0.24, 0.008); part(a, ear, A, px, lw);
            paint(a, tube(m, mix(base, bend, 0.45), mix(bend, tip, 0.12), mix(bend, tip, 0.68), i == 0 ? 0.17 : 0.11, 0.006), vec3(1.0, 0.68, 0.76), px);
        }
        float head = c_ell(q - vec2(0.0, -0.14), vec2(0.73, 0.63)); part(a, head, A, px, lw);
        paint(a, c_ell(q - vec2(0.0, 0.17), vec2(0.34, 0.22)), pale, px);
        for (int i = 0; i < 2; i++) paint(a, c_seg(m, vec2(0.46, 0.12 + 0.09 * float(i)), vec2(0.98, 0.05 + 0.19 * float(i))) - 0.011, dark, px);
        float glint = 0.5 + 0.5 * sin(t * 3.0);
        vec2 g = q - vec2(0.0, -0.55); float gem = c_ell(g, vec2(0.14, 0.19));
        paint(a, gem - 0.09, vec3(1.0, 0.5, 0.55) * (0.65 + 0.35 * glint), px); part(a, gem, vec3(0.9, 0.08, 0.28), px, lw * 0.6);
        paint(a, c_ell(g - vec2(0.0, 0.04), vec2(0.075, 0.09)), vec3(1.0, 0.32, 0.45), px); paint(a, length(g - vec2(-0.04, -0.07)) - 0.035, vec3(1.0), px);
        face = vec2(0.0, -0.1); fs = 0.62;
    } else if (k == 13) {                                                                // phoenix
        float flap = sin(t * 4.0) * 0.18;
        vec3 flame = mix(A, gold, sat(0.6 - q.y * 0.5 + 0.15 * sin(t * 8.0 + q.x * 6.0)));
        for (int i = -2; i <= 2; i++) { float fi = float(i), s = sin(t * 4.0 + fi * 1.8) * 0.12;
            float feather = tube(q, vec2(fi * 0.1, 0.55), vec2(fi * 0.4 - s, 1.1), vec2(fi * 0.55 + s, 1.62 - 0.1 * abs(fi)), 0.16, 0.012);
            part(a, feather, mix(A, gold, sat((q.y - 0.8) * 1.4)), px, lw * 0.7); }
        vec2 w = rot(flap) * (m - vec2(0.35, 0.12));
        float wing = tube(w, vec2(0.0), vec2(0.65, -0.55), vec2(1.25, -0.82), 0.25, 0.015);
        for (int i = 0; i < 4; i++) { float fi = float(i); wing = min(wing, tube(w, vec2(0.15 + 0.2 * fi, -0.1 - 0.1 * fi), vec2(0.55 + 0.22 * fi, 0.05 - 0.14 * fi), vec2(0.8 + 0.2 * fi, 0.45 - 0.27 * fi), 0.15, 0.01)); }
        part(a, wing, mix(A, gold, sat((length(w) - 0.45) * 1.1)), px, lw);
        part(a, c_ell(q - vec2(0.0, 0.34), vec2(0.45, 0.52)), flame, px, lw); paint(a, c_ell(q - vec2(0.0, 0.46), vec2(0.24, 0.3)), mix(gold, vec3(1.0), 0.45), px);
        for (int i = -1; i <= 1; i++) { float fi = float(i), s = sin(t * 7.0 + fi * 2.0) * 0.1;
            part(a, tube(q, vec2(fi * 0.16, -0.7), vec2(fi * 0.42 - 0.05, -1.15), vec2(fi * 0.34 + 0.3 + s, -1.45 + 0.1 * abs(fi)), 0.13, 0.008), mix(A, gold, sat(-q.y - 0.8)), px, lw * 0.7); }
        part(a, c_ell(q - vec2(0.0, -0.32), vec2(0.55, 0.51)), flame, px, lw);
        for (int i = 0; i < 12; i++) { float fi = float(i), life = fract(t * 0.4 + hash11(fi));
            vec2 at = vec2((hash11(fi + 3.0) - 0.5) * 2.8 + sin(t + fi) * 0.1, 1.3 - life * 2.8); paint(a, length(q - at) - 0.04 * (1.0 - life), mix(gold, A, life), px); }
        face = vec2(0.0, -0.36); fs = 0.55;
    } else if (k == 14) {                                                                // hydra
        vec3 belly = mix(A, vec3(1.0, 0.95, 0.6), 0.6);
        part(a, tube(q, vec2(0.3, 0.9), vec2(1.1, 1.15), vec2(1.45, 0.55 + wag), 0.24, 0.03), A, px, lw);
        vec2 heads[3];
        heads[0] = vec2(-0.86, -0.34 + 0.08 * sin(t * 2.2)); heads[1] = vec2(0.86, -0.34 + 0.08 * sin(t * 2.2 + 2.0)); heads[2] = vec2(0.02 * sway, -0.98 + 0.07 * sin(t * 2.2 + 4.0));
        for (int i = 0; i < 3; i++) { vec2 h = heads[i]; float neck = tube(q, vec2(h.x * 0.25, 0.6), vec2(h.x * 0.25, h.y * 0.4 + 0.2), h + vec2(0.0, 0.2), 0.24, 0.16);
            part(a, neck, A, px, lw); paint(a, tube(q, vec2(h.x * 0.25, 0.6), vec2(h.x * 0.25, h.y * 0.4 + 0.2), h + vec2(0.0, 0.2), 0.11, 0.07), belly, px); }
        part(a, c_ell(m - vec2(0.42, 1.04), vec2(0.24, 0.14)), A * 0.85, px, lw);
        part(a, c_ell(q - vec2(0.0, 0.72), vec2(0.62, 0.4)), A, px, lw); paint(a, c_ell(q - vec2(0.0, 0.8), vec2(0.34, 0.26)), belly, px);
        for (int i = 0; i < 3; i++) { vec2 z = q - heads[i]; vec2 zm = vec2(abs(z.x), z.y);
            part(a, c_tri(zm, vec2(0.12, -0.3), vec2(0.45, -0.62), vec2(0.4, -0.12)), vec3(0.95, 0.88, 0.65), px, lw * 0.7);
            part(a, smin_(c_ell(z, vec2(0.45, 0.38)), c_ell(z - vec2(0.0, 0.2), vec2(0.34, 0.22)), 0.08), A, px, lw);
            chibi_face(a, (z - vec2(0.0, -0.04)) / 0.44, p_emotion, t + float(i) * 1.3, px / 0.44); }
        return a;
    } else if (k == 15) {                                                                // chinese dragon
        vec3 mane = vec3(0.98, 0.72, 0.16), cream = vec3(1.0, 0.9, 0.62);
        vec2 before = vec2(-0.1, 0.0); float body = 1e3, along = 0.0, best = 1e3, fins = 1e3;
        for (int i = 1; i <= 26; i++) {                                                  // a long body in an S, waving
            float s = float(i) / 26.0;
            vec2 now = vec2(sin(s * PI * 2.2) * 1.05 * (0.4 + 0.6 * s) + 0.1 * sin(t * 3.0 - s * 7.0) * s - 0.1 * (1.0 - s), s * 1.45);
            vec2 e = now - before, w = q - before; float h = sat(dot(w, e) / max(dot(e, e), 1e-6));
            float d = length(w - e * h) - mix(0.27, 0.035, s); if (d < best) { best = d; along = (float(i - 1) + h) / 26.0; }
            body = min(body, d);
            if (i % 3 == 0) { vec2 n = normalize(vec2(e.y, -e.x)), mid = now + n * mix(0.25, 0.05, s);
                fins = min(fins, c_tri(q, mid - normalize(e) * 0.09, mid + normalize(e) * 0.09, mid + n * 0.2 * (1.0 - s * 0.6) + normalize(e) * 0.08)); }
            before = now;
        }
        part(a, fins, mane, px, lw * 0.6);
        part(a, c_tri(q - before, vec2(-0.04, -0.06), vec2(0.42, -0.2), vec2(0.22, 0.24)) - 0.03, mane, px, lw * 0.7);
        part(a, body, A, px, lw); paint(a, max(body + 0.08, abs(fract(along * 22.0) - 0.5) - 0.12), cream, px);
        for (int i = 0; i < 2; i++) { vec2 at = i == 0 ? vec2(0.62, 0.52) : vec2(-0.72, 0.98);
            part(a, min(c_seg(q, at, at + vec2(0.12, 0.2)) - 0.07, min(c_seg(q, at + vec2(0.12, 0.2), at + vec2(0.0, 0.34)) - 0.035, c_seg(q, at + vec2(0.12, 0.2), at + vec2(0.24, 0.34)) - 0.035)), A, px, lw * 0.7); }
        vec2 z = q - vec2(-0.1, -0.34 + sway * 0.03); vec2 zm = vec2(abs(z.x), z.y);
        float ruff = 1e3; for (int i = 0; i < 7; i++) { float an = PI * (0.05 + 0.9 * float(i) / 6.0);
            vec2 out_ = vec2(cos(an), sin(an) * 0.75); ruff = min(ruff, tube(z, out_ * 0.35, out_ * 0.7 + vec2(0.0, 0.08), out_ * 0.95 + vec2(0.0, -0.02 + 0.05 * sin(t * 3.0 + float(i))), 0.2, 0.012)); }
        part(a, ruff, mane, px, lw * 0.7);
        part(a, min(tube(zm, vec2(0.25, -0.4), vec2(0.34, -0.85), vec2(0.6, -1.08), 0.08, 0.02), tube(zm, vec2(0.32, -0.68), vec2(0.48, -0.66), vec2(0.64, -0.76), 0.052, 0.015)), cream * 0.92, px, lw * 0.6);
        part(a, c_ell(zm - vec2(0.62, -0.28), vec2(0.22, 0.12)), A, px, lw * 0.7);
        float head = smin_(c_ell(z - vec2(0.0, -0.14), vec2(0.62, 0.45)), c_ell(z - vec2(0.0, 0.2), vec2(0.5, 0.28)), 0.14);
        part(a, head, A, px, lw); paint(a, c_ell(z - vec2(0.0, 0.25), vec2(0.38, 0.19)), cream, px);
        paint(a, length(vec2(abs(z.x) - 0.13, z.y - 0.13)) - 0.04, A * 0.4, px);
        paint(a, tube(zm, vec2(0.26, 0.2), vec2(0.8, 0.06 + wag * 0.5), vec2(1.02, 0.55 + wag), 0.038, 0.01), mane, px);
        for (int i = -1; i <= 1; i++) part(a, c_ell(rot(float(i) * 0.5) * (z - vec2(float(i) * 0.14, -0.57)), vec2(0.07, 0.17)), mane, px, lw * 0.5);
        chibi_face(a, (z - vec2(0.0, -0.14)) / 0.56, p_emotion, t, px / 0.56);
        vec2 pearl = q - vec2(-1.18, 0.3 + 0.07 * sin(t * 2.5));
        paint(a, length(pearl) - 0.27, vec3(1.0, 0.85, 0.4), px); part(a, length(pearl) - 0.2, vec3(0.85, 0.96, 1.0), px, lw * 0.5); paint(a, length(pearl + vec2(0.06, 0.07)) - 0.055, vec3(1.0), px);
        return a;
    } else if (k == 16) {                                                                // basilisk: the serpent king
        vec3 belly = mix(A, vec3(1.0, 0.92, 0.45), 0.7), crest = vec3(0.85, 0.16, 0.16);
        part(a, c_ell(q - vec2(0.0, 0.86), vec2(1.05, 0.32)), A * 0.82, px, lw);
        part(a, tube(q, vec2(0.75, 0.9), vec2(1.55, 0.8), vec2(1.42, 0.2 + wag), 0.17, 0.02), A * 0.82, px, lw);
        for (int i = 0; i < 6; i++) paint(a, abs(length(q - vec2(-0.75 + 0.3 * float(i), 0.82)) - 0.13) - 0.016 + max(0.0, q.y - 0.84), A * 0.55, px);
        part(a, c_ell(q - vec2(0.0, 0.58), vec2(0.72, 0.29)), A, px, lw);
        float neck = tube(q, vec2(0.12, 0.55), vec2(-0.45, 0.15), vec2(sway * 0.06, -0.4), 0.29, 0.22); part(a, neck, A, px, lw);
        paint(a, tube(q, vec2(0.1, 0.55), vec2(-0.45, 0.16), vec2(sway * 0.06, -0.4), 0.14, 0.11), belly, px);
        vec2 z = q - vec2(sway * 0.06, -0.52); vec2 zm = vec2(abs(z.x), z.y);
        for (int i = -2; i <= 2; i++) { float fi = float(i); part(a, c_tri(z, vec2(fi * 0.22 - 0.13, -0.3), vec2(fi * 0.22 + 0.13, -0.3), vec2(fi * 0.38, -1.0 + 0.11 * fi * fi)), crest, px, lw * 0.7); }
        part(a, c_tri(zm, vec2(0.5, -0.22), vec2(1.02, -0.3), vec2(0.6, 0.22)) - 0.02, crest, px, lw * 0.7);
        part(a, c_ell(z, vec2(0.68, 0.5)), A, px, lw);
        for (int i = -1; i <= 1; i++) paint(a, length(z - vec2(float(i) * 0.15, -0.36 + 0.04 * float(i * i))) - 0.055, gold, px);
        eye_patches(a, z, vec2(0.0, 0.0), 0.62, px);
        chibi_face(a, z / 0.62, p_emotion, t, px / 0.62);
        float flick = step(0.65, fract(t * 1.1));
        if (flick > 0.5) paint(a, min(c_seg(z, vec2(0.0, 0.44), vec2(0.02, 0.62)), min(c_seg(z, vec2(0.02, 0.62), vec2(-0.08, 0.74)), c_seg(z, vec2(0.02, 0.62), vec2(0.12, 0.74)))) - 0.022, crest, px);
        return a;
    } else if (k == 17) {                                                                // dokkaebi: the goblin of Korean folk tales
        vec3 hide = vec3(0.98, 0.7, 0.16), hair = vec3(0.14, 0.22, 0.3);
        float fire = sin(t * 3.0) * 0.08;                                                // its little blue fires
        for (int i = 0; i < 2; i++) { vec2 f = q - vec2(i == 0 ? -1.3 : 1.3, -0.55 + (i == 0 ? fire : -fire) * 2.0);
            float d = smin_(length(f) - 0.14, c_tri(f, vec2(-0.12, -0.04), vec2(0.12, -0.04), vec2(0.04 * sin(t * 9.0 + float(i)), -0.42)), 0.06);
            paint(a, d - 0.05, vec3(0.2, 0.5, 1.0), px); paint(a, d + 0.04, vec3(0.75, 0.95, 1.0), px); }
        for (int i = -1; i <= 1; i += 2) part(a, c_ell(q - vec2(float(i) * 0.3, 1.02), vec2(0.21, 0.13)), A * 0.85, px, lw);
        part(a, c_ell(q - vec2(0.0, 0.56), vec2(0.5, 0.44)), A, px, lw);
        float skirt = max(c_ell(q - vec2(0.0, 0.72), vec2(0.58, 0.3)), 0.62 - q.y);
        for (int i = -2; i <= 2; i++) skirt = min(skirt, c_tri(q, vec2(float(i) * 0.22 - 0.13, 0.82), vec2(float(i) * 0.22 + 0.13, 0.82), vec2(float(i) * 0.24, 1.05)));
        part(a, skirt, hide, px, lw); for (int i = -2; i <= 2; i++) paint(a, max(skirt + 0.02, c_tri(q, vec2(float(i) * 0.23 - 0.06, 0.62), vec2(float(i) * 0.23 + 0.06, 0.62), vec2(float(i) * 0.23, 0.86))), dark, px);
        float locks = c_ell(q - vec2(0.0, -0.24), vec2(0.96, 0.8));
        for (int i = 0; i < 11; i++) { float an = PI * (0.85 + 1.3 * float(i) / 10.0); locks = min(locks, length(q - vec2(0.0, -0.24) - vec2(cos(an) * 0.94, sin(an) * 0.78)) - 0.2); }
        part(a, locks, hair, px, lw);
        for (int i = -1; i <= 1; i += 2) { float x = float(i); float horn = tube(q, vec2(x * 0.34, -0.78), vec2(x * 0.42, -1.18), vec2(x * 0.7, -1.4), 0.15, 0.012);
            part(a, horn, vec3(1.0, 0.92, 0.7), px, lw * 0.8); }
        part(a, c_ell(m - vec2(0.8, -0.08), vec2(0.22, 0.12)), A, px, lw);
        part(a, c_ell(q - vec2(0.0, -0.12), vec2(0.74, 0.62)), A, px, lw);
        part(a, c_tri(q, vec2(-0.66, -0.62), vec2(0.66, -0.62), vec2(0.05, -0.34)) - 0.05, hair, px, lw * 0.8);
        chibi_face(a, (q - vec2(0.0, -0.08)) / 0.64, p_emotion, t, px / 0.64);
        if (p_emotion != 21 && face_parts != 1) for (int i = -1; i <= 1; i += 2) part(a, c_tri(q, vec2(float(i) * 0.17 - 0.055, 0.2), vec2(float(i) * 0.17 + 0.055, 0.2), vec2(float(i) * 0.18, 0.075)), white, px, lw * 0.5);
        float swing = sin(t * 2.4) * 0.14; vec2 c = rot(-0.5 - swing) * (q - vec2(0.62, 0.58));   // the magic club
        float club = c_seg(c, vec2(0.0, 0.05), vec2(0.0, -0.85)) - mix(0.07, 0.2, sat(-c.y / 0.85));
        for (int i = 0; i < 3; i++) for (int j = -1; j <= 1; j += 2) { vec2 at = vec2(float(j) * 0.16, -0.45 - 0.2 * float(i)); part(a, c_tri(c, at + vec2(0.0, -0.08), at + vec2(0.0, 0.08), at + vec2(float(j) * 0.14, 0.0)), white * 0.85, px, lw * 0.5); }
        part(a, club, vec3(0.55, 0.34, 0.18), px, lw);
        part(a, length(q - vec2(0.6, 0.55)) - 0.15, A, px, lw);
        return a;
    } else if (k == 18) {                                                                // wyvern: two legs, and wings for arms
        float flap = sin(t * 4.0) * 0.22; vec3 belly = mix(A, vec3(1.0, 0.92, 0.55), 0.65);
        vec2 w = rot(flap) * (m - vec2(0.34, 0.14));
        part(a, bat_wing(w), mix(A, vec3(1.0, 0.6, 0.3), 0.55), px, lw);
        part(a, tube(w, vec2(0.0, 0.05), vec2(0.6, -0.5), vec2(1.22, -0.76), 0.11, 0.025), A, px, lw * 0.7);
        vec2 sting = vec2(1.3, 0.55 + wag);
        part(a, tube(q, vec2(0.2, 0.72), vec2(1.15, 1.35), sting, 0.24, 0.05), A, px, lw);
        part(a, c_tri(q - sting, vec2(-0.16, 0.03), vec2(0.16, 0.03), vec2(0.1, -0.34)) - 0.02, vec3(0.9, 0.25, 0.3), px, lw * 0.7);
        part(a, c_ell(m - vec2(0.33, 0.98), vec2(0.22, 0.15)), A * 0.85, px, lw);
        for (int i = -1; i <= 1; i++) paint(a, length(m - vec2(0.33 + 0.11 * float(i), 1.09)) - 0.038, white, px);
        part(a, c_ell(q - vec2(0.0, 0.48), vec2(0.45, 0.52)), A, px, lw); paint(a, c_ell(q - vec2(0.0, 0.58), vec2(0.27, 0.36)), belly, px);
        for (int i = 0; i < 3; i++) paint(a, abs(q.y - 0.44 - 0.16 * float(i)) - 0.012 + max(0.0, abs(q.x) - 0.2), belly * 0.75, px);
        part(a, tube(m, vec2(0.36, -0.68), vec2(0.62, -1.08), vec2(1.0, -1.12), 0.13, 0.012), vec3(0.95, 0.88, 0.65), px, lw * 0.8);
        part(a, c_tri(q, vec2(-0.18, -0.78), vec2(0.18, -0.78), vec2(0.0, -1.14)), vec3(0.9, 0.25, 0.3), px, lw * 0.7);
        float head = smin_(c_ell(q - vec2(0.0, -0.36), vec2(0.66, 0.54)), c_ell(q - vec2(0.0, -0.02), vec2(0.46, 0.27)), 0.14);
        part(a, head, A, px, lw); paint(a, length(vec2(abs(q.x) - 0.15, q.y + 0.04)) - 0.035, A * 0.35, px);
        face = vec2(0.0, -0.4); fs = 0.62;
    } else {                                                                             // yeti
        vec3 skin = mix(A, vec3(0.35, 0.5, 0.78), 0.6);
        for (int i = -1; i <= 1; i++) part(a, tube(q, vec2(float(i) * 0.13, -0.6), vec2(float(i) * 0.2, -1.12), vec2(float(i) * 0.42 + 0.14 + wag * 0.4, -1.26 + 0.1 * float(i * i)), 0.15, 0.012), A, px, lw);
        for (int i = -1; i <= 1; i += 2) part(a, c_ell(q - vec2(float(i) * 0.4, 1.02), vec2(0.34, 0.17)), skin, px, lw);
        float fur = c_ell(q - vec2(0.0, 0.14), vec2(0.82, 0.84));
        for (int i = 0; i < 22; i++) { float an = float(i) / 22.0 * TAU; fur = min(fur, c_tri(q - vec2(0.0, 0.14), vec2(cos(an - 0.2) * 0.74, sin(an - 0.2) * 0.76), vec2(cos(an + 0.2) * 0.74, sin(an + 0.2) * 0.76), vec2(cos(an) * 0.98, sin(an) * 1.0))); }
        part(a, fur, A, px, lw);
        float wave_ = sin(t * 3.0) * 0.14;
        for (int i = -1; i <= 1; i += 2) { float x = float(i); vec2 hand = vec2(x * 1.06, 0.6 - (i > 0 ? 0.62 + wave_ : 0.0));
            part(a, tube(q, vec2(x * 0.6, 0.12), vec2(x * 1.04, 0.18), hand, 0.22, 0.18), A * 0.97, px, lw); part(a, length(q - hand) - 0.17, skin, px, lw); }
        float mask = smin_(c_ell(vec2(abs(q.x) - 0.2, q.y + 0.24), vec2(0.34, 0.32)), c_ell(q - vec2(0.0, -0.01), vec2(0.5, 0.33)), 0.1);
        part(a, mask, mix(skin, vec3(1.0), 0.55), px, lw * 0.7);
        for (int i = -1; i <= 1; i++) paint(a, c_tri(q, vec2(float(i) * 0.2 - 0.14, -0.62), vec2(float(i) * 0.2 + 0.14, -0.62), vec2(float(i) * 0.24, -0.38)), A, px);
        face = vec2(0.0, -0.18); fs = 0.58;
    }
    chibi_face(a, (q - face) / fs, p_emotion, t, px / fs);
    if (k == 12) paint(a, c_ell(q - face - vec2(0.0, 0.11), vec2(0.06, 0.042)), dark, px);
    if (k == 13) part(a, c_tri(q - face, vec2(-0.1, 0.09), vec2(0.1, 0.09), vec2(0.0, 0.3)) - 0.015, gold, px, lw * 0.6);
    return a;
}

vec4 monster(vec2 q, float px, float t, int k) {
    if (k >= 12) return monster2(q, px, t, k);
    vec4 a = vec4(0.0); float lw = 0.045; vec3 A = p_color; vec2 m = vec2(abs(q.x), q.y); vec2 face = vec2(0.0); float fs = 0.68;
    float wag = sin(t * 5.0) * 0.12;
    if (k == 0) { for (int i = -1; i <= 1; i += 2) part(a, c_ell(q - vec2(float(i) * 0.36, 0.86), vec2(0.22, 0.14)), A * 0.8, px, lw);
        part(a, c_seg(q, vec2(0.0, -0.7), vec2(wag, -1.1)) - 0.035, A * 0.8, px, lw * 0.6); part(a, length(q - vec2(wag, -1.14)) - 0.11, vec3(1.0, 0.85, 0.3), px, lw * 0.6);
        part(a, c_ell(q - vec2(0.0, 0.06), vec2(0.86, 0.82)), A, px, lw); if (p_emotion == 21) return a;
        if (face_parts != 2) {
        part(a, length(q - vec2(0.0, -0.16)) - 0.4, vec3(0.98), px, lw * 0.7);
        vec2 look = vec2(sin(t * 0.8), cos(t * 1.1) * 0.5) * 0.1; float lid = smoothstep(0.92, 0.96, fract(t * 0.3));
        paint(a, length(q - vec2(0.0, -0.16) - look) - 0.19, vec3(0.1, 0.05, 0.15), px); paint(a, length(q - vec2(-0.07, -0.24) - look) - 0.065, vec3(1.0), px);
        paint(a, max(length(q - vec2(0.0, -0.16)) - 0.41, q.y + 0.57 - lid * 0.82), A * 0.85, px);
        }
        if (face_parts != 1) {
        paint(a, max(length(q - vec2(0.0, 0.34)) - 0.24, 0.34 - q.y), vec3(0.35, 0.05, 0.2), px); paint(a, c_tri(q, vec2(-0.14, 0.34), vec2(-0.02, 0.34), vec2(-0.08, 0.47)), vec3(1.0), px);
        }
        return a; }
    if (k == 1) { vec2 z = rot(wag) * (q - vec2(0.45, 0.72)); part(a, min(c_seg(z, vec2(0.0), vec2(0.6, -0.05)) - 0.06, c_tri(z, vec2(0.52, -0.2), vec2(0.92, -0.14), vec2(0.6, 0.16))), A * 0.8, px, lw);
        part(a, max(length(m - vec2(0.48, -0.62)) - 0.42, -(length(m - vec2(0.24, -0.82)) - 0.42)), vec3(0.95, 0.85, 0.6), px, lw);
        part(a, c_ell(m - vec2(0.78, 0.2), vec2(0.28, 0.13)), A, px, lw); part(a, length(q - vec2(0.0, 0.08)) - 0.72, A, px, lw); part(a, c_ell(m - vec2(0.3, 0.83), vec2(0.18, 0.11)), A * 0.8, px, lw); }
    else if (k == 2) { float an = atan(q.x, q.y); float d = length(q) - 0.82 - 0.07 * abs(sin(an * 13.0 + sin(t * 3.0) * 0.4));
        for (int i = -1; i <= 1; i += 2) { part(a, c_tri(q, vec2(float(i) * 0.2, -0.7), vec2(float(i) * 0.82, -1.1), vec2(float(i) * 0.66, -0.4)), vec3(0.96, 0.9, 0.75), px, lw); part(a, c_ell(q - vec2(float(i) * 0.4, 0.88), vec2(0.24, 0.14)), A * 0.75, px, lw); }
        part(a, d, A, px, lw); paint(a, c_ell(q - vec2(0.0, 0.14), vec2(0.6, 0.52)), mix(A, vec3(1.0), 0.45), px); }
    else if (k == 3) { part(a, c_ell(q - vec2(0.0, 0.48), vec2(0.52, 0.55)), vec3(1.0, 0.93, 0.8), px, lw); float cap = max(c_ell(q - vec2(0.0, -0.16), vec2(1.08, 0.82)), q.y - 0.14);
        part(a, cap, A, px, lw); for (int i = 0; i < 5; i++) { float fi = float(i); paint(a, max(cap + 0.05, c_ell(q - vec2(-0.72 + fi * 0.36, -0.3 - 0.36 * sin((fi + 0.5) / 5.0 * PI) + 0.14 * mod(fi, 2.0)), vec2(0.15, 0.12))), vec3(1.0), px); } face = vec2(0.0, 0.44); fs = 0.55; }
    else if (k == 4) { part(a, c_seg(q, vec2(0.0, -0.66), vec2(0.16, -1.02)) - 0.1, vec3(0.35, 0.5, 0.15), px, lw);
        for (int i = -2; i <= 2; i += 2) part(a, c_ell(q - vec2(float(i) * 0.26, 0.08), vec2(0.52, 0.76 - 0.05 * abs(float(i)))), A * (1.0 - 0.07 * abs(float(i))), px, lw * 0.7);
        part(a, c_ell(q - vec2(0.0, 0.1), vec2(0.45, 0.8)), A, px, lw * 0.5); face = vec2(0.0, 0.04); }
    else if (k == 5) { part(a, c_ell(q - vec2(0.0, 0.52), vec2(0.46, 0.36)), A, px, lw); part(a, c_ell(q - vec2(0.0, -0.12), vec2(0.88, 0.78)), A, px, lw);
        for (int i = -2; i <= 2; i++) paint(a, max(abs(q.x - float(i) * 0.15) - 0.014, abs(q.y - 0.72) - 0.11), A * 0.35, px);
        paint(a, length(vec2(abs(q.x) - 0.36, q.y + 0.08)) - 0.25, A * 0.16, px); }
    else if (k == 6) { for (int i = -1; i <= 1; i += 2) { vec2 tip = vec2(float(i) * 0.52 + wag * float(i), -1.16); part(a, c_seg(q, vec2(float(i) * 0.3, -0.6), tip) - 0.04, A, px, lw * 0.6); part(a, length(q - tip) - 0.13, vec3(1.0, 0.5, 0.8), px, lw * 0.6); }
        part(a, c_ell(q - vec2(0.0, 0.66), vec2(0.34, 0.4)), A * 0.85, px, lw); part(a, c_ell(q - vec2(0.0, -0.14), vec2(0.96, 0.7)), A, px, lw); face = vec2(0.0, -0.1); fs = 0.76; }
    else if (k == 7) { part(a, c_seg(q, vec2(0.0, -0.72), vec2(0.0, -1.08)) - 0.035, A * 0.7, px, lw * 0.6); part(a, length(q - vec2(0.0, -1.12)) - 0.11, fract(t * 1.4) > 0.5 ? vec3(1.0, 0.3, 0.3) : vec3(0.5, 0.15, 0.15), px, lw * 0.6);
        part(a, length(vec2(m.x - 0.92, q.y + 0.14)) - 0.16, A * 0.7, px, lw); vec2 z = abs(q - vec2(0.0, -0.14)) - vec2(0.72, 0.46); part(a, length(max(z, 0.0)) + min(max(z.x, z.y), 0.0) - 0.16, A, px, lw);
        z = abs(q - vec2(0.0, -0.14)) - vec2(0.6, 0.36); paint(a, length(max(z, 0.0)) + min(max(z.x, z.y), 0.0) - 0.08, vec3(0.75, 0.95, 1.0), px);
        part(a, max(abs(q.x) - 0.42, abs(q.y - 0.72) - 0.2), A * 0.85, px, lw); paint(a, length(vec2(abs(q.x) - 0.14, q.y - 0.72)) - 0.07, vec3(1.0, 0.8, 0.3), px); face = vec2(0.0, -0.14); fs = 0.62; }
    else if (k == 8) { float open_ = 0.18 + 0.14 * abs(sin(t * 2.0)); vec2 z = abs(q - vec2(0.0, 0.52)) - vec2(0.84, 0.36); part(a, length(max(z, 0.0)) + min(max(z.x, z.y), 0.0) - 0.04, A, px, lw);
        paint(a, max(abs(q.x) - 0.78, abs(q.y - 0.16 + open_ * 0.5) - open_ * 0.5), vec3(0.18, 0.02, 0.08), px);
        for (int i = -3; i <= 3; i++) { float x = float(i) * 0.23; paint(a, c_tri(q, vec2(x - 0.11, 0.17), vec2(x + 0.11, 0.17), vec2(x, 0.02)), vec3(1.0), px); paint(a, c_tri(q, vec2(x, 0.17 - open_), vec2(x + 0.22, 0.17 - open_), vec2(x + 0.11, 0.3 - open_)), vec3(1.0), px); }
        // the tongue lolls out over the lower teeth and down the front
        float tongue = tube(q, vec2(0.12, 0.13 - open_ * 0.5), vec2(0.24, 0.12), vec2(0.22 + wag, 0.5), 0.13, 0.17);
        part(a, tongue, vec3(1.0, 0.4, 0.55), px, lw * 0.6);
        paint(a, max(tongue + 0.05, tube(q, vec2(0.14, 0.13 - open_ * 0.4), vec2(0.24, 0.16), vec2(0.22 + wag, 0.46), 0.012, 0.012)), vec3(0.8, 0.2, 0.4), px);
        float lid = max(c_ell(q - vec2(0.0, 0.16 - open_), vec2(0.88, 0.7)), q.y - 0.17 + open_); part(a, lid, A * 1.12, px, lw);
        paint(a, max(lid + 0.04, abs(abs(q.x) - 0.5) - 0.08), vec3(0.95, 0.75, 0.2), px); paint(a, max(abs(abs(q.x) - 0.5) - 0.08, abs(q.y - 0.54) - 0.34), vec3(0.95, 0.75, 0.2), px);
        face = vec2(0.0, -0.22 - open_); fs = 0.55; chibi_face(a, (q - face) / fs, p_emotion, t, px / fs); return a; }
    else if (k == 9) {
        part(a, min(c_seg(q, vec2(-0.5, 0.1), vec2(-0.86, 0.1)), c_seg(q, vec2(-0.86, 0.1), vec2(-0.86, -0.28))) - 0.17, A, px, lw); part(a, min(c_seg(q, vec2(0.5, -0.12), vec2(0.86, -0.12)), c_seg(q, vec2(0.86, -0.12), vec2(0.86, -0.5))) - 0.17, A, px, lw);
        float body = c_seg(q, vec2(0.0, -0.5), vec2(0.0, 0.5)) - 0.52; part(a, body, A, px, lw); for (int i = -1; i <= 1; i++) paint(a, max(body + 0.06, abs(q.x - float(i) * 0.28) - 0.016), A * 0.72, px);
        for (int i = 0; i < 5; i++) paint(a, length(q - vec2(cos(float(i)) * 0.14, -1.0 + 0.0) - vec2(sin(float(i) * 1.3) * 0.14, sin(float(i) * 2.0) * 0.07)) - 0.1, vec3(1.0, 0.5, 0.7), px); face = vec2(0.0, -0.18); fs = 0.55; }
    else if (k == 10) {     // flame sprite: every layer is built round the same middle, where the face sits
        vec2 mid = vec2(0.0, 0.28); float lean = sin(t * 4.0) * 0.14 + sin(t * 7.3) * 0.05;
        float d = smin_(length(q - mid) - 0.74, tube(q, mid + vec2(0.0, -0.3), vec2(-lean * 0.6, -0.75), vec2(lean, -1.38), 0.46, 0.012), 0.16);
        for (int i = -1; i <= 1; i += 2) { float x = float(i), lick = sin(t * 6.0 + x * 1.7) * 0.09;
            d = smin_(d, tube(q, mid + vec2(x * 0.42, -0.28), vec2(x * 0.72, -0.32), vec2(x * 0.62 + lick * 0.5, -0.78 + lick), 0.24, 0.01), 0.07); }
        part(a, d, vec3(0.86, 0.15, 0.02), px, lw);
        float inner = smin_(length(q - mid - vec2(0.0, 0.03)) - 0.62, tube(q, mid + vec2(0.0, -0.3), vec2(-lean * 0.4, -0.55), vec2(lean * 0.7, -1.0), 0.34, 0.01), 0.16);
        paint(a, inner, A, px);
        paint(a, length(q - mid - vec2(0.0, 0.07)) - 0.5, mix(A, vec3(1.0, 0.95, 0.4), 0.75), px);
        face = mid + vec2(0.0, -0.02); }
    else { float d = c_tri(q, vec2(0.0, -0.72), vec2(-0.74, 0.6), vec2(0.74, 0.6)) - 0.3; part(a, d, A, px, lw); part(a, max(d + 0.02, max(abs(q.x) - 0.38, 0.5 - q.y)), vec3(0.13, 0.2, 0.14), px, lw * 0.6); face = vec2(0.0, 0.02); fs = 0.58; }
    chibi_face(a, (q - face) / fs, p_emotion, t, px / fs);
    return a;
}
vec3 effect(vec2 uv) {
    face_parts = p_face;
    float R = p_radius, px0 = 1.5 / u_res.y; vec2 p = uv * vec2(aspect(), 1.0); vec3 col = tex(uv);
    for (int i = 0; i < p_count; i++) {
        vec4 b = buddy(i, p_count, p_move, vec2(p_center_x * aspect(), p_center_y), R, u_time);
        vec2 q = (p - b.xy) / (R * b.zw);
        if (abs(q.x) > 2.4 || abs(q.y) > 2.3) continue;
        vec4 a = monster(q, px0 / R, u_time + float(i) * 1.7, p_kind);
        col = col * (1.0 - a.a) + a.rgb;
    }
    return col;
}
