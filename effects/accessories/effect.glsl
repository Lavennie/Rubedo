// q: units of the accessory's size, origin at the handle, y down
vec4 gear(vec2 q, float px, float t) {
    vec4 acc = vec4(0.0); vec3 c1 = p_color, c2 = p_color2; float lw = 0.035;
    int it = p_item; vec2 m = vec2(abs(q.x), q.y);
    if (it == 0) {                                                        // sunglasses
        float lens = c_ell(m - vec2(0.52, 0.06), vec2(0.45, 0.34)); lens = max(lens, -(q.y + 0.17));
        part(acc, min(c_seg(q, vec2(-0.2, -0.1), vec2(0.2, -0.1)) - 0.05, c_seg(m, vec2(0.9, -0.1), vec2(1.18, -0.22)) - 0.05), c1, px, 0.0);
        paint(acc, lens - 0.07, c1, px);
        float shine = step(abs(fract((q.x + q.y * 0.8 - t * 0.25) * 0.9) - 0.5), 0.07);
        paint(acc, lens, mix(c1, c2, sat(0.45 - q.y * 1.4)) * 0.8 + shine * 0.45, px);
    } else if (it == 1) {                                                 // pixel glasses
        vec2 g = floor(q / 0.11); float x = g.x, y = g.y; float on_ = 0.0, white = 0.0;
        if (y == -2.0 && x >= -11.0 && x <= 10.0) on_ = 1.0;
        float ax = x < 0.0 ? -x - 1.0 : x;
        if (y >= -1.0 && y <= 2.0 && ax >= 1.0 + max(0.0, y - 0.0) && ax <= 8.0 - max(0.0, y)) on_ = 1.0;
        if (on_ > 0.5 && ((x + y == -7.0) || (x + y == -5.0) || (x + y == 3.0) || (x + y == 5.0)) && y >= -1.0 && y <= 1.0) white = 1.0;
        if (on_ > 0.5) acc = vec4(white > 0.5 ? c2 : c1, 1.0);
    } else if (it == 2) {                                                 // round glasses
        float r = length(m - vec2(0.5, 0.0)) - 0.36;
        float al = sat(0.5 - r / px) * 0.28; acc = vec4(c2 * al, al);
        paint(acc, abs(r) - 0.045, c1, px);
        paint(acc, min(max(abs(length(q - vec2(0.0, 0.08)) - 0.2) - 0.035, q.y + 0.01), c_seg(m, vec2(0.86, -0.05), vec2(1.1, -0.18)) - 0.035), c1, px);
        paint(acc, max(abs(r + 0.1) - 0.018, dot(m - vec2(0.5, 0.0), vec2(0.6, 0.8))), vec3(1.0), px);
    } else if (it == 3) {                                                 // googly eyes
        for (int i = -1; i <= 1; i += 2) { vec2 c = vec2(float(i) * 0.45, 0.0); float R = i < 0 ? 0.42 : 0.36;
            part(acc, length(q - c) - R, c1, px, lw);
            vec2 look_ = vec2(sin(t * 3.1 + float(i)) + 0.4 * sin(t * 7.0), cos(t * 2.3 + float(i) * 2.0)) * R * 0.3;
            paint(acc, length(q - c - look_) - R * 0.5, c2, px); paint(acc, length(q - c - look_ + vec2(R * 0.16)) - R * 0.13, vec3(1.0), px); }
    } else if (it == 4) {                                                 // crown (sits above the point)
        float band = max(abs(q.x) - 0.75, abs(q.y - 0.2) - 0.2);
        float d = band;
        for (int i = -2; i <= 2; i++) { float x = float(i) * 0.36, h = mod(float(i), 2.0) == 0.0 ? 0.65 : 0.42;
            d = min(d, c_tri(q, vec2(x - 0.24, 0.05), vec2(x + 0.24, 0.05), vec2(x, -h))); }
        d = max(d, abs(q.x) - 0.75);
        for (int i = -2; i <= 2; i++) { float x = float(i) * 0.36, h = mod(float(i), 2.0) == 0.0 ? 0.65 : 0.42; d = min(d, length(q - vec2(x, -h)) - 0.075); }
        part(acc, d, c1 * (0.85 + 0.3 * sat(-q.y)) + 0.4 * exp(-pow((q.x + q.y * 0.5 - fract(t * 0.3) * 3.0 + 1.5) * 7.0, 2.0)), px, lw);
        paint(acc, max(abs(q.y - 0.31) - 0.025, abs(q.x) - 0.74), c1 * 0.65, px);
        for (int i = -1; i <= 1; i++) part(acc, c_ell(q - vec2(float(i) * 0.42, 0.14), vec2(0.09, i == 0 ? 0.13 : 0.09)), i == 0 ? c2 : vec3(0.2, 0.6, 1.0), px, 0.02);
    } else if (it == 5) {                                                 // party hat
        float cone = c_tri(q, vec2(-0.55, 0.3), vec2(0.55, 0.3), vec2(0.0, -0.95));
        part(acc, cone, mix(c1, c2, step(0.5, fract((q.y + q.x * 0.6) * 2.6))), px, lw);
        float pom = length(q - vec2(0.0, -0.98)) - 0.17 - 0.03 * sin(atan(q.y + 0.98, q.x) * 11.0);
        part(acc, pom, c2, px, lw);
        for (int i = -3; i <= 3; i++) part(acc, length(q - vec2(float(i) * 0.17, 0.31)) - 0.11, c2 * 1.1, px, 0.02);
    } else if (it == 6 || it == 7 || it == 8) {
        if (it == 6) {                                                    // santa hat
            vec2 tip = vec2(0.78 + 0.05 * sin(t * 2.0), 0.02 + 0.04 * sin(t * 2.6));
            float d = c_tri(q, vec2(-0.66, 0.2), vec2(0.62, 0.2), vec2(0.05, -0.85)) - 0.05;
            d = min(d, c_tri(q, vec2(-0.2, -0.65), vec2(0.35, -0.3), tip) - 0.06);
            part(acc, d, c1 * (0.8 + 0.3 * sat(-q.x - q.y * 0.3)), px, lw);
            part(acc, length(q - tip) - 0.17 - 0.025 * noise(q * 16.0), c2, px, lw);
            part(acc, c_seg(q, vec2(-0.66, 0.27), vec2(0.66, 0.27)) - 0.17 - 0.035 * noise(q * 14.0), c2, px, lw);
        } else if (it == 7) {                                             // witch hat
            float d = c_tri(q, vec2(-0.55, 0.22), vec2(0.55, 0.22), vec2(-0.02, -0.75)) - 0.03;
            d = min(d, c_tri(q, vec2(-0.14, -0.52), vec2(0.13, -0.5), vec2(0.5, -1.05)) - 0.02);
            part(acc, c_ell(q - vec2(0.0, 0.27), vec2(1.05, 0.22)), c1 * 0.85, px, lw);
            part(acc, d, c1, px, lw);
            paint(acc, max(d, abs(q.y - 0.08) - 0.1), c2 * 0.55, px);
            part(acc, max(abs(q.x) - 0.13, abs(q.y - 0.08) - 0.13), c2, px, 0.025); paint(acc, max(abs(q.x) - 0.06, abs(q.y - 0.08) - 0.06), c2 * 0.4, px);
        } else {                                                          // top hat
            part(acc, c_ell(q - vec2(0.0, 0.26), vec2(0.92, 0.17)), c1, px, lw);
            float d = max(abs(q.x) - 0.52 - 0.06 * sat(-q.y), abs(q.y + 0.3) - 0.54);
            part(acc, d, c1 + 0.14 * exp(-pow((q.x + 0.28) * 7.0, 2.0)), px, lw);
            paint(acc, max(d, abs(q.y - 0.07) - 0.12), c2, px);
            part(acc, c_ell(q - vec2(0.0, -0.84), vec2(0.6, 0.1)), c1 * 1.4 + 0.05, px, 0.02);
        }
    } else if (it == 9 || it == 10 || it == 11) {                         // ears and horns
        float wig = 0.07 * sin(t * 2.0) * step(0.8, sin(t * 0.7));
        if (it == 9) { vec2 w = rot(-wig) * (m - vec2(0.6, 0.0));
            part(acc, c_tri(w, vec2(-0.34, 0.18), vec2(0.34, 0.3), vec2(0.2, -0.55)) - 0.06, c1, px, lw);
            paint(acc, c_tri(w, vec2(-0.16, 0.12), vec2(0.21, 0.18), vec2(0.15, -0.32)) - 0.04, c2, px); }
        else if (it == 10) { bool flop = q.x > 0.0; vec2 w = rot(-0.2 - wig) * (m - vec2(0.38, 0.0));
            if (flop) { float d = min(c_seg(w, vec2(0.0, 0.15), vec2(0.0, -0.6)), c_seg(w, vec2(0.0, -0.6), vec2(0.45, -0.55))) - 0.2; part(acc, d, c1, px, lw);
                paint(acc, min(c_seg(w, vec2(0.0, 0.05), vec2(0.0, -0.58)), c_seg(w, vec2(0.0, -0.58), vec2(0.4, -0.55))) - 0.09, c2, px); }
            else { part(acc, c_ell(w - vec2(0.0, -0.5), vec2(0.22, 0.68)), c1, px, lw); paint(acc, c_ell(w - vec2(0.0, -0.5), vec2(0.11, 0.5)), c2, px); } }
        else { vec2 w = m - vec2(0.55, 0.1);
            float d = max(length(w - vec2(-0.1, -0.1)) - 0.45, -(length(w - vec2(-0.33, -0.22)) - 0.43));
            d = max(d, max(w.y - 0.12, -w.x - 0.18));
            part(acc, d - 0.02, mix(c1, c2, sat(-w.y * 1.6 - 0.1)), px, lw); }
    } else if (it == 12) {                                                // halo
        vec2 w = q - vec2(0.0, 0.05 * sin(t * 2.0));
        float ring = abs(c_ell(w, vec2(0.85, 0.27))) - 0.07;
        float gl = 0.55 * exp(-max(ring, 0.0) * 9.0) * (0.85 + 0.15 * sin(t * 5.0)); acc = vec4(c1 * gl, gl);
        paint(acc, ring, mix(c1, c2, sat(0.3 - w.y * 3.0)), px);
    } else if (it == 13 || it == 14) {                                    // bows
        float droop = it == 13 ? 1.0 : 0.0;
        if (droop > 0.5) part(acc, c_tri(m, vec2(0.05, 0.05), vec2(0.6, 0.85), vec2(0.18, 0.95)) - 0.05, c1 * 0.85, px, lw);
        float wing = it == 13 ? c_ell(rot(-0.28) * (m - vec2(0.55, -0.08)), vec2(0.56, 0.36)) : c_tri(m, vec2(0.0, 0.0), vec2(0.9, -0.45), vec2(0.9, 0.45)) - 0.07;
        part(acc, wing, c1, px, lw);
        paint(acc, c_ell(rot(it == 13 ? -0.28 : 0.0) * (m - vec2(0.56, -0.1)), vec2(0.3, 0.09)), mix(c1, c2, 0.6), px);
        part(acc, c_ell(q, vec2(0.18, 0.22)), c1 * 1.1, px, lw);
    } else if (it == 15) {                                                // mustache
        vec2 w = m - vec2(0.0, 0.03 * sin(t * 4.0) * m.x);
        float d = c_ell(rot(-0.25) * (w - vec2(0.3, 0.05)), vec2(0.38, 0.2));
        d = min(d, c_ell(rot(0.15) * (w - vec2(0.6, 0.09)), vec2(0.35, 0.13)));
        float curl = max(abs(length(w - vec2(0.9, -0.06)) - 0.14) - 0.055 * sat(w.y + 0.95), -(w.y + 0.06) - 0.06 * step(0.9, w.x));
        d = min(d, curl);
        part(acc, d, mix(c1, c2, sat(noise(vec2(w.x * 6.0, w.y * 40.0 - w.x * 14.0)) * 1.6 - 0.5)), px, lw * 0.6);
    } else if (it == 16) {                                                // headphones
        float band = max(abs(length(q * vec2(1.0, 1.05)) - 0.88) - 0.075, q.y);
        part(acc, band, c2, px, lw);
        float beat = 1.0 + 0.05 * pow(0.5 + 0.5 * sin(t * 6.0), 4.0);
        vec2 w = (m - vec2(0.9, 0.12)) / beat;
        part(acc, c_ell(w - vec2(-0.1, 0.0), vec2(0.17, 0.36)), c2 * 1.3, px, lw);
        part(acc, c_ell(w - vec2(0.08, 0.0), vec2(0.2, 0.33)), c1, px, lw);
        paint(acc, length(w - vec2(0.1, 0.0)) - 0.09, c1 * 1.5, px);
    } else if (it == 17) {                                                // blush cheeks
        vec2 w = m - vec2(0.7, 0.0);
        float a = 0.7 * exp(-dot(w * vec2(1.0, 1.7), w * vec2(1.0, 1.7)) * 14.0); acc = vec4(c1 * a, a);
        for (int i = -1; i <= 1; i++) paint(acc, c_seg(w, vec2(float(i) * 0.12 + 0.04, -0.07), vec2(float(i) * 0.12 - 0.04, 0.07)) - 0.016, c1 * 0.8, px);
        float tw = 0.7 + 0.3 * sin(t * 5.0 + sign(q.x) * 1.5); vec2 g = (m - vec2(0.98, -0.3)) / (0.17 * tw);
        paint(acc, (pow(abs(g.x), 0.55) + pow(abs(g.y), 0.55) - 1.0) * 0.1, c2, px);
    } else if (it == 18) {                                                // clown nose
        float s = 1.0 + 0.08 * pow(max(sin(t * 2.5), 0.0), 8.0);
        part(acc, length(q) - 0.5 * s, c1 * (1.15 - 0.7 * sat(length(q - vec2(-0.15, -0.18)))), px, lw);
        paint(acc, c_ell(rot(0.7) * (q - vec2(-0.2, -0.23)), vec2(0.14, 0.085)), c2, px);
    } else {                                                              // flower crown
        for (int i = 0; i < 9; i++) { float f = (float(i) + 0.5) / 9.0 * 2.0 - 1.0; vec2 at = vec2(f * 0.95, 0.28 * f * f - 0.08);
            paint(acc, c_ell(rot(f * 1.3 + 0.6) * (q - at - vec2(0.11, 0.02)), vec2(0.19, 0.08)), c2, px);
            paint(acc, c_ell(rot(f * 1.3 - 0.7) * (q - at + vec2(0.11, -0.05)), vec2(0.17, 0.07)), c2 * 0.8, px); }
        int order[7] = int[](0, 6, 1, 5, 2, 4, 3);
        for (int k = 0; k < 7; k++) { int i = order[k]; float f = float(i) / 6.0 * 2.0 - 1.0; vec2 w = q - vec2(f * 0.85, 0.3 * f * f - 0.12);
            float R = 0.24 - 0.07 * abs(f), a = atan(w.y, w.x) + float(i) + 0.15 * sin(t + float(i));
            vec3 c = i % 3 == 0 ? c1 : i % 3 == 1 ? vec3(1.0, 0.96, 0.92) : mix(c1, vec3(1.0, 0.85, 0.3), 0.75);
            part(acc, length(w) - R * (0.75 + 0.3 * pow(abs(cos(a * 2.5)), 0.5)), c, px, 0.02);
            part(acc, length(w) - R * 0.3, vec3(1.0, 0.8, 0.15), px, 0.015); }
    }
    return acc;
}
vec3 effect(vec2 uv) {
    float t = t_speed * TAU, since = u_time - p_start;
    vec3 base = tex(uv);
    if (since < 0.0) return base;
    float R = max(p_radius, 0.01);
    vec2 q = (uv - vec2(p_center_x, p_center_y)) * vec2(aspect(), 1.0);
    float k = p_drop > 0.0 ? sat(since / p_drop) : 1.0;
    float fall = (1.0 - k * k) * (p_center_y + R * 1.5);
    float squash = p_drop > 0.0 ? sin(sat((since - p_drop) / 0.35) * PI) * 0.14 : 0.0;
    q.y += fall + p_bob * R * 0.3 * sin(t * 2.2) * k;
    q = rot(-radians(p_angle) - (1.0 - k) * 0.7) * q / R;
    q *= vec2(1.0 - squash, 1.0 + squash);
    float px = 1.2 / (u_res.y * R);
    if (max(abs(q.x), abs(q.y)) > 1.9) return base;
    float sh = gear(q - vec2(0.05, 0.08), px * 5.0, t).a;
    vec4 g = gear(q, px, t);
    base *= 1.0 - 0.22 * sh * (1.0 - g.a);
    return base * (1.0 - g.a) + g.rgb;
}
