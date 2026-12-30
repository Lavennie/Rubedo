float smin_(float a, float b, float k) { float h = sat(0.5 + 0.5 * (b - a) / k); return mix(b, a, h) - k * h * (1.0 - h); }

// The second batch of animals. They share the face drawing with the first.
void eye_patches(inout vec4 a, vec2 q, vec2 face, float fs, float px) {      // so eyes show on dark fur and feathers
    paint(a, length(vec2(abs(q.x - face.x) - 0.42 * fs, q.y - face.y)) - 0.25 * fs, vec3(1.0), px);
}
void hooked_beak(inout vec4 a, vec2 q, vec3 c, float size, float px, float lw) {
    q /= size;
    float d = min(c_ell(q - vec2(0.0, 0.02), vec2(0.2, 0.14)), c_tri(q, vec2(-0.14, 0.04), vec2(0.14, 0.04), vec2(0.03, 0.34)) - 0.015);
    part(a, d * size, c, px, lw);
    paint(a, c_seg(q, vec2(-0.13, 0.08), vec2(0.04, 0.13)) * size - 0.012, c * 0.4, px);
}
vec4 animal2(vec2 q, float px, float t, int k) {
    vec4 a = vec4(0.0); float lw = 0.04; vec3 A = p_color, B = p_color2; vec2 m = vec2(abs(q.x), q.y);
    vec2 face = vec2(0.0, -0.18); float fs = 0.62;
    float wag = sin(t * 6.0) * 0.18, sway = sin(t * 2.0);
    vec3 gold = vec3(1.0, 0.68, 0.14), white = vec3(0.98, 0.96, 0.92), dark = vec3(0.16, 0.1, 0.12);
    if (k == 25) {                                                                       // chicken
        for (int i = 0; i < 2; i++) { part(a, c_seg(m, vec2(0.26, 0.86), vec2(0.28, 1.06)) - 0.05, gold, px, lw * 0.6);
            part(a, c_seg(m, vec2(0.18, 1.1), vec2(0.42, 1.1)) - 0.045, gold, px, lw * 0.6); }
        for (int i = 0; i < 3; i++) part(a, c_ell(rot(0.5 + 0.32 * float(i) + wag * 0.3) * (q - vec2(0.72, 0.1 + 0.17 * float(i))), vec2(0.15, 0.36)), A * 0.95, px, lw);
        for (int i = -1; i <= 1; i++) part(a, length(q - vec2(float(i) * 0.19, -0.82 + 0.09 * float(i * i))) - 0.17, B, px, lw);
        part(a, c_ell(q - vec2(0.0, 0.1), vec2(0.76, 0.86)), A, px, lw);
        float flap = sin(t * 7.0) * 0.12 * step(0.55, fract(t * 0.4));
        part(a, c_ell(rot(0.35 + flap) * (m - vec2(0.74, 0.32)), vec2(0.19, 0.38)), A * 0.93, px, lw);
        part(a, c_ell(q - vec2(0.0, 0.3), vec2(0.11, 0.16)), B, px, lw * 0.7);
        face = vec2(0.0, -0.28); fs = 0.58;
    } else if (k == 26 || k == 35) {                                                     // horse and deer
        bool deer = k == 35; vec3 hoof = deer ? vec3(0.25, 0.15, 0.1) : A * 0.3;
        if (!deer) part(a, tube(q, vec2(0.45, 0.45), vec2(1.18, 0.2), vec2(0.95 + wag, 1.0), 0.17, 0.05), B, px, lw);
        else part(a, c_ell(rot(-0.8 + wag) * (q - vec2(0.62, 0.38)), vec2(0.11, 0.22)), B, px, lw);
        for (int i = 0; i < 2; i++) { float x = i == 0 ? 0.46 : 0.24; vec2 foot = vec2(x, i == 0 ? 0.98 : 1.08);
            part(a, c_seg(m, vec2(x - 0.04, 0.55), foot) - (deer ? 0.085 : 0.12), A * (i == 0 ? 0.82 : 1.0), px, lw);
            paint(a, max(c_seg(m, vec2(x - 0.04, 0.55), foot) - (deer ? 0.085 : 0.12), foot.y - 0.06 - q.y), hoof, px); }
        part(a, c_ell(q - vec2(0.0, 0.55), vec2(0.55, 0.4)), A, px, lw);
        if (deer) { for (int i = 0; i < 6; i++) paint(a, length(q - vec2(-0.36 + 0.14 * float(i) + 0.0, 0.5 + 0.16 * mod(float(i), 2.0))) - 0.045, B, px);
            for (int i = 0; i < 1; i++) { float horn = min(tube(m, vec2(0.24, -0.72), vec2(0.3, -1.2), vec2(0.62, -1.42), 0.065, 0.035),
                    min(tube(m, vec2(0.33, -1.06), vec2(0.56, -1.04), vec2(0.72, -1.14), 0.045, 0.025), tube(m, vec2(0.38, -1.2), vec2(0.28, -1.36), vec2(0.3, -1.52), 0.042, 0.022)));
                part(a, horn, vec3(0.55, 0.36, 0.2), px, lw * 0.7); }
            part(a, c_ell(rot(0.95 + wag * 0.3) * (m - vec2(0.78, -0.5)), vec2(0.16, 0.4)), A, px, lw); paint(a, c_ell(rot(0.95 + wag * 0.3) * (m - vec2(0.8, -0.5)), vec2(0.07, 0.27)), vec3(1.0, 0.68, 0.7), px);
        } else { part(a, c_tri(m, vec2(0.2, -0.68), vec2(0.6, -1.2), vec2(0.66, -0.46)), A, px, lw); paint(a, c_tri(m, vec2(0.36, -0.68), vec2(0.55, -0.98), vec2(0.57, -0.58)), vec3(1.0, 0.68, 0.7), px);
            part(a, tube(q, vec2(0.05, -0.92), vec2(1.0, -0.8), vec2(0.72 + wag * 0.4, 0.35), 0.24, 0.08), B, px, lw); }
        float head = smin_(c_ell(q - vec2(0.0, -0.28), vec2(0.66, 0.6)), c_ell(q - vec2(0.0, 0.13), vec2(deer ? 0.34 : 0.45, 0.3)), 0.14);
        part(a, head, A, px, lw);
        paint(a, c_ell(q - vec2(0.0, 0.17), vec2(deer ? 0.27 : 0.4, 0.23)), deer ? B : mix(A, B, 0.0) * 1.18 + 0.06, px);
        if (deer) paint(a, c_ell(q - vec2(0.0, 0.01), vec2(0.11, 0.075)), dark, px);
        else paint(a, length(vec2(abs(q.x) - 0.23, q.y - 0.14)) - 0.045, A * 0.35, px);
        if (!deer) { part(a, c_tri(q, vec2(-0.3, -0.84), vec2(0.34, -0.86), vec2(-0.12 + wag * 0.3, -0.48)) - 0.03, B, px, lw); }
        face = vec2(0.0, -0.28); fs = 0.62;
    } else if (k == 27) {                                                                // peacock
        for (int i = -4; i <= 4; i++) { float an = float(i) * 0.33 + sin(t * 1.5 + float(i)) * 0.02; vec2 z = rot(-an) * (q - vec2(0.0, 0.5));
            part(a, c_ell(z - vec2(0.0, -0.95), vec2(0.27, 0.72)), i % 2 == 0 ? vec3(0.1, 0.62, 0.42) : vec3(0.16, 0.72, 0.5), px, lw * 0.6);
            paint(a, c_ell(z - vec2(0.0, -1.34), vec2(0.17, 0.22)), B, px); paint(a, c_ell(z - vec2(0.0, -1.33), vec2(0.11, 0.15)), vec3(0.1, 0.75, 0.85), px);
            paint(a, c_ell(z - vec2(0.0, -1.31), vec2(0.065, 0.09)), vec3(0.1, 0.12, 0.45), px); }
        for (int i = 0; i < 2; i++) part(a, c_seg(m, vec2(0.18, 0.86), vec2(0.22, 1.1)) - 0.04, vec3(0.7, 0.55, 0.4), px, lw * 0.6);
        part(a, c_ell(q - vec2(0.0, 0.6), vec2(0.42, 0.4)), A, px, lw); part(a, c_ell(m - vec2(0.38, 0.62), vec2(0.14, 0.28)), A * 0.8, px, lw);
        for (int i = -1; i <= 1; i++) { vec2 tip = vec2(float(i) * 0.26 + sway * 0.02, -0.98 + 0.08 * float(i * i)); paint(a, c_seg(q, vec2(float(i) * 0.08, -0.6), tip) - 0.022, dark, px); part(a, length(q - tip) - 0.075, vec3(0.2, 0.5, 0.95), px, lw * 0.5); }
        part(a, c_ell(q - vec2(0.0, -0.22), vec2(0.5, 0.48)), A, px, lw);
        eye_patches(a, q, vec2(0.0, -0.3), 0.54, px); face = vec2(0.0, -0.3); fs = 0.54;
    } else if (k == 28) {                                                                // sparrow
        part(a, c_ell(rot(-0.75 - wag * 0.5) * (q - vec2(0.78, 0.55)), vec2(0.16, 0.52)), A * 0.75, px, lw);
        for (int i = 0; i < 2; i++) { part(a, c_seg(m, vec2(0.22, 0.82), vec2(0.24, 1.04)) - 0.032, vec3(0.85, 0.55, 0.45), px, lw * 0.6);
            part(a, c_seg(m, vec2(0.13, 1.08), vec2(0.36, 1.08)) - 0.03, vec3(0.85, 0.55, 0.45), px, lw * 0.6); }
        float body = c_ell(q - vec2(0.0, 0.1), vec2(0.82, 0.82)); part(a, body, A, px, lw);
        paint(a, max(body + 0.02, c_ell(q - vec2(0.0, 0.5), vec2(0.58, 0.55))), B, px);
        paint(a, max(body + 0.02, c_ell(q - vec2(0.0, -0.66), vec2(0.6, 0.32))), A * 0.62, px);
        paint(a, max(body + 0.02, c_ell(m - vec2(0.56, 0.04), vec2(0.26, 0.22))), white, px);
        paint(a, c_tri(q, vec2(-0.17, 0.12), vec2(0.17, 0.12), vec2(0.0, 0.46)) - 0.03, A * 0.3, px);
        float flap = sin(t * 9.0) * 0.25 * step(0.6, fract(t * 0.5)); vec2 w = rot(0.45 + flap) * (m - vec2(0.78, 0.3));
        part(a, c_ell(w, vec2(0.21, 0.44)), A * 0.82, px, lw); paint(a, max(c_ell(w, vec2(0.19, 0.42)), abs(w.y - 0.04) - 0.045), white, px);
        face = vec2(0.0, -0.18); fs = 0.6;
    } else if (k == 29) {                                                                // jellyfish
        float pulse = sin(t * 3.0) * 0.06;
        for (int i = -3; i <= 3; i++) { float fi = float(i), x = fi * 0.24; vec2 from_ = vec2(x, 0.1);
            float wave_ = sin(t * 3.0 - q.y * 5.0 + fi * 1.7) * 0.09 * sat(q.y);
            float d = c_seg(q - vec2(wave_, 0.0), from_, vec2(x * 1.25, 1.2 - 0.12 * mod(abs(fi), 2.0))) - (i % 2 == 0 ? 0.065 : 0.038);
            part(a, d, i % 2 == 0 ? B : mix(A, B, 0.4), px, lw * 0.5); }
        vec2 z = q / vec2(1.0 + pulse, 1.0 - pulse);
        float bell = max(c_ell(z - vec2(0.0, -0.05), vec2(0.96, 0.9)), z.y - 0.18);
        for (int i = -3; i <= 3; i++) bell = min(bell, length(z - vec2(float(i) * 0.265, 0.17)) - 0.145);
        part(a, bell, A, px, lw); paint(a, c_ell(rot(0.65) * (z - vec2(-0.46, -0.55)), vec2(0.23, 0.1)), mix(A, vec3(1.0), 0.75), px);
        for (int i = 0; i < 3; i++) paint(a, length(z - vec2(0.38 + 0.17 * float(i), -0.6 + 0.19 * float(i))) - 0.055, mix(A, vec3(1.0), 0.55), px);
        face = vec2(0.0, -0.22); fs = 0.66;
    } else if (k == 30) {                                                                // dolphin
        float kick = sin(t * 4.0) * 0.12;
        vec2 end = vec2(0.92, 0.62 + kick);
        part(a, min(c_ell(rot(0.55) * (q - end - vec2(0.2, -0.08)), vec2(0.34, 0.13)), c_ell(rot(-0.95) * (q - end - vec2(0.0, 0.2)), vec2(0.34, 0.13))), A, px, lw);
        part(a, c_tri(q, vec2(-0.12, -0.52), vec2(0.46, -1.12), vec2(0.6, -0.3)) - 0.02, A, px, lw);
        float body = smin_(c_ell(q - vec2(-0.3, -0.02), vec2(0.72, 0.62)), tube(q, vec2(-0.1, -0.1), vec2(0.7, -0.14), end, 0.47, 0.1), 0.2);
        float snout = c_seg(q, vec2(-0.8, 0.17), vec2(-1.22, 0.24)) - 0.14;
        body = smin_(body, snout, 0.08); part(a, body, A, px, lw);
        paint(a, max(body + 0.03, c_ell(rot(-0.22) * (q - vec2(-0.45, 0.55)), vec2(1.0, 0.38))), B, px);
        if (face_parts != 1) paint(a, c_seg(q, vec2(-1.27, 0.26), vec2(-0.76, 0.3)) - 0.017, A * 0.35, px);
        part(a, c_ell(rot(-0.6 - wag) * (q - vec2(0.12, 0.54)), vec2(0.15, 0.36)), A * 0.88, px, lw);
        face = vec2(-0.42, -0.14); fs = 0.55;
    } else if (k == 31) {                                                                // t-rex
        part(a, tube(q, vec2(0.25, 0.6), vec2(0.95, 0.9), vec2(1.36, 0.28 + wag), 0.33, 0.04), A, px, lw);
        part(a, c_ell(m - vec2(0.36, 0.98), vec2(0.27, 0.16)), A * 0.85, px, lw);
        part(a, c_ell(q - vec2(0.05, 0.54), vec2(0.52, 0.48)), A, px, lw); paint(a, c_ell(q - vec2(0.0, 0.64), vec2(0.3, 0.34)), B, px);
        for (int i = 0; i < 3; i++) paint(a, abs(q.y - 0.5 - 0.14 * float(i)) - 0.012 + max(0.0, abs(q.x) - 0.24), B * 0.78, px);
        part(a, min(c_seg(m, vec2(0.34, 0.42), vec2(0.6, 0.56 + wag * 0.3)) - 0.07, c_seg(m, vec2(0.6, 0.56 + wag * 0.3), vec2(0.66, 0.68 + wag * 0.3)) - 0.035), A, px, lw * 0.7);
        for (int i = 0; i < 4; i++) part(a, c_tri(q, vec2(0.45 + 0.02 * float(i), -0.7 + 0.24 * float(i)), vec2(0.94 - 0.06 * float(i), -0.66 + 0.26 * float(i)), vec2(0.5 + 0.02 * float(i), -0.44 + 0.24 * float(i))), B * 0.82, px, lw * 0.6);
        float head = smin_(c_ell(q - vec2(0.0, -0.4), vec2(0.72, 0.58)), c_ell(q - vec2(-0.05, -0.02), vec2(0.82, 0.34)), 0.16);
        part(a, head, A, px, lw);
        if (face_parts != 1) {
        paint(a, max(head + 0.04, abs(q.y - 0.1) - 0.016), A * 0.3, px);
        for (int i = -4; i <= 4; i++) { float x = float(i) * 0.15 - 0.04; paint(a, c_tri(q, vec2(x - 0.06, 0.1), vec2(x + 0.06, 0.1), vec2(x, 0.21)), white, px); }
        }
        paint(a, length(vec2(abs(q.x + 0.04) - 0.14, q.y + 0.16)) - 0.032, A * 0.3, px);
        face = vec2(-0.02, -0.52); fs = 0.62;
    } else if (k == 32) {                                                                // brachiosaurus
        part(a, tube(q, vec2(0.55, 0.52), vec2(1.3, 0.5), vec2(1.42, 1.0 + wag * 0.4), 0.22, 0.03), A, px, lw);
        for (int i = 0; i < 4; i++) { float x = -0.3 + 0.32 * float(i) + (i > 1 ? 0.12 : 0.0); part(a, c_seg(q, vec2(x, 0.6), vec2(x, 1.04 - (i % 2 == 0 ? 0.06 : 0.0))) - 0.13, A * (i % 2 == 0 ? 0.8 : 1.0), px, lw); }
        float body = c_ell(q - vec2(0.22, 0.5), vec2(0.72, 0.45));
        body = smin_(body, tube(q, vec2(-0.15, 0.45), vec2(-0.86, 0.1), vec2(-0.45 + sway * 0.06, -0.72), 0.3, 0.19), 0.12);
        part(a, body, A, px, lw); paint(a, max(body + 0.04, c_ell(q - vec2(0.0, 0.86), vec2(0.62, 0.3))), B, px);
        for (int i = 0; i < 5; i++) paint(a, length(q - vec2(0.02 + 0.16 * float(i), 0.24 + 0.09 * mod(float(i), 2.0))) - 0.06, A * 0.74, px);
        part(a, c_ell(q - vec2(-0.45 + sway * 0.06, -0.82), vec2(0.5, 0.4)), A, px, lw);
        face = vec2(-0.45 + sway * 0.06, -0.86); fs = 0.46;
    } else if (k == 33) {                                                                // triceratops
        part(a, tube(q, vec2(0.4, 0.6), vec2(1.0, 0.86), vec2(1.3, 0.62 + wag), 0.26, 0.04), A, px, lw);
        float frill = length(q - vec2(0.0, -0.26)) - 0.86;
        for (int i = 0; i < 9; i++) { float an = PI * (0.95 + 1.1 * float(i) / 8.0); part(a, length(q - vec2(0.0, -0.26) - vec2(cos(an), sin(an)) * 0.88) - 0.13, B, px, lw); }
        part(a, c_ell(q - vec2(0.0, 0.6), vec2(0.66, 0.44)), A, px, lw); part(a, c_ell(m - vec2(0.4, 0.98), vec2(0.22, 0.15)), A, px, lw);
        part(a, frill, A * 0.9, px, lw); paint(a, frill + 0.17, mix(A, B, 0.45), px);
        part(a, c_tri(m, vec2(0.22, -0.55), vec2(0.66, -1.28), vec2(0.5, -0.42)) - 0.02, white, px, lw);
        float head = smin_(c_ell(q - vec2(0.0, -0.12), vec2(0.62, 0.52)), c_ell(q - vec2(0.0, 0.3), vec2(0.34, 0.27)), 0.15);
        part(a, head, A, px, lw); paint(a, c_tri(q, vec2(-0.17, 0.42), vec2(0.17, 0.42), vec2(0.0, 0.57)) - 0.02, vec3(0.9, 0.76, 0.45), px);
        part(a, c_tri(q, vec2(-0.12, 0.28), vec2(0.12, 0.28), vec2(0.0, 0.03)) - 0.015, white, px, lw * 0.7);
        face = vec2(0.0, -0.2); fs = 0.6;
    } else if (k == 34) {                                                                // velociraptor
        part(a, tube(q, vec2(0.2, 0.4), vec2(0.9, 0.5), vec2(1.45, -0.18 + wag), 0.27, 0.025), A, px, lw);
        for (int i = 0; i < 2; i++) { float x = i == 0 ? 0.42 : 0.02; vec3 c = A * (i == 0 ? 0.78 : 1.0);
            part(a, smin_(c_ell(rot(0.5) * (q - vec2(x, 0.55)), vec2(0.17, 0.3)), min(c_seg(q, vec2(x + 0.08, 0.72), vec2(x + 0.18, 0.92)) - 0.085, c_seg(q, vec2(x + 0.18, 0.92), vec2(x - 0.06, 1.08)) - 0.07), 0.06), c, px, lw);
            paint(a, tube(q, vec2(x - 0.02, 1.0), vec2(x - 0.2, 0.9), vec2(x - 0.22, 1.08), 0.05, 0.008), white, px); }
        float body = smin_(c_ell(rot(0.35) * (q - vec2(0.1, 0.36)), vec2(0.5, 0.34)), tube(q, vec2(-0.05, 0.3), vec2(-0.4, 0.1), vec2(-0.25, -0.3), 0.26, 0.2), 0.12);
        part(a, body, A, px, lw); paint(a, max(body + 0.04, c_ell(rot(0.7) * (q - vec2(-0.3, 0.38)), vec2(0.42, 0.2))), B, px);
        for (int i = 0; i < 4; i++) paint(a, max(body + 0.05, c_seg(q, vec2(0.0 + 0.16 * float(i), 0.02 + 0.08 * float(i)), vec2(0.02 + 0.16 * float(i), 0.3 + 0.08 * float(i))) - 0.04), A * 0.66, px);
        part(a, min(c_seg(q, vec2(-0.18, 0.28), vec2(-0.55, 0.52 + wag * 0.2)) - 0.075, min(c_seg(q, vec2(-0.55, 0.52 + wag * 0.2), vec2(-0.74, 0.5)) - 0.03, c_seg(q, vec2(-0.55, 0.52 + wag * 0.2), vec2(-0.68, 0.66)) - 0.03)), A, px, lw * 0.7);
        for (int i = 0; i < 3; i++) part(a, c_ell(rot(-0.9 + 0.35 * float(i)) * (q - vec2(0.1 + 0.08 * float(i), -0.82 + 0.17 * float(i))), vec2(0.07, 0.24)), B * 0.85, px, lw * 0.6);
        float head = smin_(c_ell(q - vec2(-0.2, -0.54), vec2(0.5, 0.43)), c_ell(rot(-0.22) * (q - vec2(-0.66, -0.34)), vec2(0.46, 0.21)), 0.14);
        part(a, head, A, px, lw);
        if (face_parts != 1) {
        paint(a, max(head + 0.03, abs(q.y + 0.22 - 0.0 * q.x - 0.18 * (q.x + 0.6)) - 0.014) + max(0.0, q.x + 0.35), A * 0.3, px);
        for (int i = 0; i < 4; i++) { float x = -1.0 + 0.14 * float(i), y = -0.22 + 0.18 * (x + 0.6); paint(a, c_tri(q, vec2(x - 0.045, y), vec2(x + 0.045, y), vec2(x, y + 0.085)), white, px); }
        }
        paint(a, length(q - vec2(-0.98, -0.44)) - 0.03, A * 0.3, px);
        face = vec2(-0.25, -0.62); fs = 0.46;
    } else if (k == 36 || k == 37) {                                                     // eagle and vulture
        bool eagle = k == 36;
        float flap = sin(t * (eagle ? 4.0 : 2.0)) * 0.14;
        vec2 w = rot(flap + (eagle ? 0.12 : -0.3)) * (m - vec2(0.38, 0.2));
        float wing = c_ell(w - vec2(0.45, -0.08), vec2(0.55, 0.3));
        for (int i = 0; i < 4; i++) wing = min(wing, c_ell(rot(-0.5 + 0.4 * float(i)) * (w - vec2(0.82 - 0.1 * float(i), -0.14 + 0.15 * float(i))), vec2(0.34, 0.085)));
        part(a, wing, A * 0.85, px, lw);
        for (int i = -1; i <= 1; i++) part(a, c_ell(rot(float(i) * 0.4) * (q - vec2(float(i) * 0.2, 0.92)), vec2(0.13, 0.26)), eagle ? B : A * 0.7, px, lw);
        for (int i = 0; i < 2; i++) for (int j = -1; j <= 1; j++) part(a, c_seg(m, vec2(0.24, 0.86), vec2(0.24 + 0.11 * float(j), 1.08)) - 0.035, eagle ? gold : vec3(0.75, 0.62, 0.55), px, lw * 0.5);
        part(a, c_ell(q - vec2(0.0, 0.4), vec2(0.55, 0.56)), A, px, lw);
        for (int i = 0; i < 3; i++) paint(a, abs(length(q - vec2((float(i) - 1.0) * 0.24, 0.46 + 0.11 * float(i == 1))) - 0.11) - 0.016 + max(0.0, 0.46 - q.y), A * 0.6, px);
        if (eagle) {
            float head = c_ell(q - vec2(0.0, -0.34), vec2(0.62, 0.58));
            for (int i = -2; i <= 2; i++) head = min(head, c_tri(q, vec2(float(i) * 0.22 - 0.14, 0.0), vec2(float(i) * 0.22 + 0.14, 0.0), vec2(float(i) * 0.27, 0.36 - 0.04 * float(i * i))));
            part(a, head, B, px, lw); face = vec2(0.0, -0.42); fs = 0.55;
        } else {
            part(a, c_seg(q, vec2(0.0, -0.05), vec2(0.0, -0.45)) - 0.17, B, px, lw);
            float ruff = c_ell(q - vec2(0.0, 0.02), vec2(0.5, 0.2));
            for (int i = 0; i < 9; i++) ruff = min(ruff, length(q - vec2(-0.48 + 0.12 * float(i), 0.04 + 0.12 * sin(float(i) / 8.0 * PI))) - 0.13);
            part(a, ruff, white, px, lw);
            part(a, c_ell(q - vec2(0.0, -0.56), vec2(0.45, 0.45)), B, px, lw);
            for (int i = -1; i <= 1; i++) paint(a, c_seg(q, vec2(float(i) * 0.08, -0.98), vec2(float(i) * 0.19 + sway * 0.03, -1.17)) - 0.016, dark, px);
            face = vec2(0.0, -0.64); fs = 0.48;
        }
    } else if (k == 38) {                                                                // shark
        float kick = sin(t * 4.0) * 0.1; vec2 end = vec2(1.05, 0.14 + kick);
        part(a, min(c_tri(q - end, vec2(-0.1, -0.02), vec2(0.45, -0.7), vec2(0.22, 0.04)), c_tri(q - end, vec2(-0.1, -0.02), vec2(0.38, 0.42), vec2(0.22, 0.0))) - 0.03, A, px, lw);
        part(a, c_tri(q, vec2(-0.3, -0.45), vec2(0.34, -1.2), vec2(0.45, -0.3)) - 0.03, A, px, lw);
        float body = smin_(c_ell(q - vec2(-0.3, 0.05), vec2(0.8, 0.66)), tube(q, vec2(0.0, 0.05), vec2(0.6, 0.05), end, 0.5, 0.09), 0.2);
        part(a, body, A, px, lw); paint(a, max(body + 0.03, 0.33 - q.y + 0.16 * sin(q.x * 2.0)), B, px);
        for (int i = 0; i < 3; i++) paint(a, c_seg(q, vec2(0.12 + 0.13 * float(i), -0.12), vec2(0.06 + 0.13 * float(i), 0.2)) - 0.016, A * 0.55, px);
        if (face_parts != 1) {
        float mouth = max(c_ell(q - vec2(-0.52, 0.34), vec2(0.42, 0.24)), 0.34 - q.y);
        part(a, mouth, vec3(0.45, 0.07, 0.12), px, lw * 0.7);
        for (int i = -3; i <= 3; i++) { float x = -0.52 + 0.11 * float(i); paint(a, max(mouth, c_tri(q, vec2(x - 0.055, 0.34), vec2(x + 0.055, 0.34), vec2(x, 0.46))), white, px); }
        }
        part(a, c_tri(q, vec2(-0.02, 0.45), vec2(0.45, 1.02 + wag * 0.3), vec2(0.35, 0.34)) - 0.03, A, px, lw);
        face = vec2(-0.5, -0.1); fs = 0.56;
    } else if (k == 39) {                                                                // mantis
        part(a, c_ell(rot(0.55) * (q - vec2(0.58, 0.55)), vec2(0.62, 0.23)), mix(A, B, 0.35), px, lw);
        for (int i = 0; i < 3; i++) paint(a, c_seg(rot(0.55) * (q - vec2(0.58, 0.55)), vec2(-0.2 + 0.24 * float(i), -0.16), vec2(-0.12 + 0.24 * float(i), 0.16)) - 0.012, A * 0.6, px);
        for (int i = 0; i < 2; i++) { float x = 0.3 + 0.3 * float(i); part(a, min(c_seg(m, vec2(0.08, 0.5), vec2(x + 0.14, 0.62 + 0.04 * float(i))) - 0.045, c_seg(m, vec2(x + 0.14, 0.62 + 0.04 * float(i)), vec2(x + 0.28, 1.1)) - 0.035), A * 0.85, px, lw * 0.7); }
        part(a, c_seg(q, vec2(0.14, 0.62), vec2(0.0, -0.2)) - 0.17, A, px, lw);
        float raise_ = sin(t * 2.5) * 0.07; vec2 elbow = vec2(0.76, 0.34 + raise_), wrist = vec2(0.5, -0.02 - raise_);
        part(a, c_seg(m, vec2(0.1, 0.1), elbow) - 0.095, A, px, lw * 0.8);
        float claw = tube(m, elbow, vec2(0.82, -0.02), wrist, 0.12, 0.07);
        for (int i = 1; i <= 3; i++) { vec2 at = mix(elbow, wrist, float(i) * 0.24); claw = min(claw, c_tri(m, at + vec2(-0.02, -0.09), at + vec2(-0.02, 0.07), at + vec2(-0.2, -0.04))); }
        part(a, claw, A * 1.08, px, lw * 0.8); part(a, tube(m, wrist, vec2(0.34, -0.06), vec2(0.34, 0.2), 0.06, 0.012), A, px, lw * 0.6);
        paint(a, max(0.0, 0.0) + tube(m, vec2(0.18, -0.9), vec2(0.3 + wag * 0.3, -1.38), vec2(0.66, -1.36), 0.028, 0.012), A * 0.35, px);
        float head = c_tri(q, vec2(-0.62, -0.82), vec2(0.62, -0.82), vec2(0.0, -0.2)) - 0.16; part(a, head, A, px, lw);
        eye_patches(a, q, vec2(0.0, -0.72), 0.7, px);
        face = vec2(0.0, -0.72); fs = 0.7;
    } else if (k == 40) {                                                                // bee
        float beat = sin(t * 30.0) * 0.18;
        for (int i = 0; i < 2; i++) { vec2 w = rot(-0.65 + beat + 0.55 * float(i)) * (m - vec2(0.66, -0.34 + 0.3 * float(i)));
            float wing = c_ell(w - vec2(0.2, -0.08), vec2(0.46 - 0.12 * float(i), 0.27 - 0.06 * float(i))); paint(a, wing - 0.03, vec3(0.35, 0.45, 0.6), px); paint(a, wing, vec3(0.86, 0.94, 1.0), px); }
        part(a, c_tri(q, vec2(-0.13, 0.9), vec2(0.13, 0.9), vec2(0.0, 1.2)), dark, px, lw * 0.6);
        for (int i = 0; i < 2; i++) { paint(a, tube(m, vec2(0.2, -0.62), vec2(0.26, -1.08), vec2(0.5 + wag * 0.2, -1.08), 0.028, 0.02), dark, px); paint(a, length(m - vec2(0.5 + wag * 0.2, -1.08)) - 0.085, dark, px); }
        float body = c_ell(q - vec2(0.0, 0.12), vec2(0.76, 0.84)); part(a, body, A, px, lw);
        paint(a, max(body + 0.01, min(abs(q.y - 0.42 - 0.12 * q.x * q.x) - 0.095, abs(q.y - 0.76 - 0.12 * q.x * q.x) - 0.085)), B, px);
        for (int i = 0; i < 2; i++) part(a, c_ell(rot(0.5) * (m - vec2(0.72, 0.3)), vec2(0.1, 0.2)), B, px, lw * 0.5);
        face = vec2(0.0, -0.14); fs = 0.66;
    } else if (k == 41) {                                                                // butterfly
        float fold = 0.72 + 0.28 * abs(cos(t * 4.0));
        vec2 w = vec2(m.x / fold, q.y);
        float upper = smin_(c_ell(rot(-0.5) * (w - vec2(0.72, -0.46)), vec2(0.72, 0.48)), c_ell(w - vec2(0.25, -0.1), vec2(0.3, 0.2)), 0.1) * fold;
        float lower = c_ell(rot(0.6) * (w - vec2(0.56, 0.52)), vec2(0.52, 0.38)) * fold;
        part(a, lower, mix(A, B, 0.35), px, lw); part(a, upper, A, px, lw);
        paint(a, max(upper + 0.1, -(upper + 0.2)), dark, px);
        paint(a, c_ell(w - vec2(0.82, -0.56), vec2(0.2, 0.17)) * fold, B, px); paint(a, c_ell(w - vec2(0.62, 0.58), vec2(0.15, 0.14)) * fold, B, px);
        for (int i = 0; i < 3; i++) paint(a, length(w - vec2(1.12 - 0.11 * float(i), -0.4 + 0.19 * float(i))) - 0.05, white, px);
        part(a, c_ell(q - vec2(0.0, 0.4), vec2(0.17, 0.5)), dark + 0.12, px, lw);
        for (int i = 0; i < 2; i++) { paint(a, tube(m, vec2(0.14, -0.6), vec2(0.2, -1.1), vec2(0.5 + wag * 0.2, -1.14), 0.026, 0.02), dark, px); paint(a, length(m - vec2(0.5 + wag * 0.2, -1.14)) - 0.08, B, px); }
        part(a, length(q - vec2(0.0, -0.3)) - 0.46, vec3(1.0, 0.9, 0.8), px, lw);
        face = vec2(0.0, -0.32); fs = 0.52;
    } else if (k == 42) {                                                                // crow
        part(a, c_ell(rot(-0.9 - wag * 0.4) * (q - vec2(0.8, 0.55)), vec2(0.2, 0.55)), A * 0.9, px, lw);
        for (int i = 0; i < 2; i++) for (int j = -1; j <= 1; j++) part(a, c_seg(m, vec2(0.24, 0.86), vec2(0.24 + 0.1 * float(j), 1.08)) - 0.028, vec3(0.45, 0.42, 0.45), px, lw * 0.5);
        for (int i = -1; i <= 1; i++) part(a, c_tri(q, vec2(-0.14, -0.66), vec2(0.14, -0.66), vec2(float(i) * 0.3 + 0.14, -1.14 + 0.08 * float(i * i))), A, px, lw * 0.7);
        part(a, c_ell(q - vec2(0.0, 0.12), vec2(0.78, 0.84)), A, px, lw);
        float flap = sin(t * 8.0) * 0.2 * step(0.6, fract(t * 0.45));
        part(a, c_ell(rot(0.4 + flap) * (m - vec2(0.76, 0.32)), vec2(0.2, 0.45)), A * 0.8 + 0.04, px, lw);
        eye_patches(a, q, vec2(0.0, -0.24), 0.62, px);
        face = vec2(0.0, -0.24); fs = 0.62;
    } else {                                                                             // manta ray
        float flap = sin(t * 2.4) * 0.28;
        paint(a, tube(q, vec2(0.0, 0.4), vec2(0.5, 0.95), vec2(0.25 + wag, 1.45), 0.06, 0.012), A * 0.7, px);
        float tip = -0.2 + flap;
        float wing = min(tube(m, vec2(0.2, -0.12), vec2(0.9, -0.38 + flap * 0.3), vec2(1.62, tip), 0.2, 0.015), c_tri(m, vec2(0.0, -0.45), vec2(1.55, tip), vec2(0.0, 0.62)) - 0.02);
        float body = smin_(wing, c_ell(q - vec2(0.0, 0.0), vec2(0.6, 0.56)), 0.16);
        for (int i = 0; i < 2; i++) body = min(body, tube(m, vec2(0.34, -0.42), vec2(0.52, -0.86), vec2(0.28, -0.96), 0.13, 0.055));
        part(a, body, A, px, lw); paint(a, c_ell(q - vec2(0.0, 0.28), vec2(0.42, 0.34)), B, px);
        for (int i = 0; i < 3; i++) paint(a, c_seg(m, vec2(0.17, 0.24 + 0.09 * float(i)), vec2(0.31, 0.21 + 0.09 * float(i))) - 0.014, A * 0.7, px);
        eye_patches(a, q, vec2(0.0, -0.18), 0.6, px);
        face = vec2(0.0, -0.18); fs = 0.6;
    }
    bool own_mouth = k == 30 || k == 31 || k == 34 || k == 38;              // dolphin, t-rex, raptor, shark
    int asked = face_parts; if (own_mouth) face_parts = 1;
    if (!own_mouth || asked != 2) chibi_face(a, (q - face) / fs, p_emotion, t, px / fs);
    face_parts = asked;
    // beaks go over the face
    if (k == 25 || k == 28) { vec2 z = q - face - vec2(0.0, 0.14); vec3 c = k == 25 ? gold : vec3(0.3, 0.22, 0.2);
        part(a, c_tri(z, vec2(-0.14, 0.02), vec2(0.14, 0.02), vec2(0.0, 0.22)) - 0.02, c, px, lw * 0.6); paint(a, c_seg(z, vec2(-0.12, 0.07), vec2(0.12, 0.07)) - 0.01, c * 0.45, px); }
    if (k == 27) part(a, c_tri(q - face, vec2(-0.09, 0.14), vec2(0.09, 0.14), vec2(0.0, 0.3)) - 0.012, vec3(0.95, 0.82, 0.55), px, lw * 0.6);
    if (k == 36) hooked_beak(a, q - face - vec2(0.0, 0.17), gold, 1.15, px, lw);
    if (k == 37) hooked_beak(a, q - face - vec2(0.0, 0.16), vec3(0.85, 0.78, 0.62), 0.95, px, lw);
    if (k == 42) hooked_beak(a, q - face - vec2(0.0, 0.15), vec3(0.42, 0.4, 0.46), 1.05, px, lw);
    return a;
}

vec4 animal(vec2 q, float px, float t, int k) {
    if (k >= 25) return animal2(q, px, t, k);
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
    if (p_emotion != 21 && (k <= 6 || k == 17 || k == 20)) paint(a, c_ell(q - face - vec2(0.0, 0.1), vec2(0.07, 0.05)), k == 4 || k == 17 ? vec3(1.0, 0.5, 0.6) : vec3(0.16, 0.08, 0.1), px);
    return a;
}
vec3 effect(vec2 uv) {
    face_parts = p_face;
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
