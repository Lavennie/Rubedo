float b_heart(vec2 p) { p.y = -p.y + 0.35; p.x = abs(p.x); if (p.y + p.x > 1.0) return length(p - vec2(0.25, 0.75)) - 0.3536;
    return sqrt(min(dot(p - vec2(0.0, 1.0), p - vec2(0.0, 1.0)), dot(p - 0.5 * max(p.x + p.y, 0.0), p - 0.5 * max(p.x + p.y, 0.0)))) * sign(p.x - p.y); }
float b_star(vec2 p, float n, float inner) { float a = atan(p.x, -p.y), k = TAU / n; a = abs(mod(a + k * 0.5, k) - k * 0.5); vec2 q = vec2(cos(a), sin(a)) * length(p);
    vec2 A = vec2(1.0, 0.0), B = vec2(cos(k * 0.5), sin(k * 0.5)) * inner, e = B - A, w = q - A; vec2 d = w - e * sat(dot(w, e) / dot(e, e)); return length(d) * sign(e.x * w.y - e.y * w.x) * -1.0; }
void lay(inout vec4 acc, float d, vec3 c, float px) { float a = sat(0.5 - d / px); acc = acc * (1.0 - a) + vec4(c * a, a); }
// s: position along the side, e: distance in from the edge (both in picture heights), L: side length
vec4 border(float s, float e, float L, float side, float px, float t) {
    float D = 0.11 * p_depth, z = 0.075 * p_size;
    vec3 c1 = p_color, c2 = p_color2;
    vec4 acc = vec4(0.0);
    int st = p_style;
    float n = max(1.0, floor(L / z + 0.5)); z = L / n;
    float id = floor(s / z), f = s - (id + 0.5) * z;                  // cell along the side
    float h = hash11(id * 7.31 + side * 31.7), h2 = hash11(id * 3.17 + side * 11.3);
    if (st == 0) {                                                    // torn paper
        float edge_ = D * (0.55 + 0.7 * fbm(vec2(s * 7.0 / p_size, side * 9.0))) + 0.012 * (fbm(vec2(s * 60.0, side)) - 0.5);
        lay(acc, e - edge_ - 0.012 - 0.008 * noise(vec2(s * 45.0, 3.0)), c2 * 0.5 + 0.5, px);
        lay(acc, e - edge_, c1 * (0.94 + 0.09 * noise(vec2(s, e) * 160.0)), px);
    } else if (st == 1) {                                             // lace
        float sc = length(vec2(f, e - D * 0.75)) - z * 0.52; float body = min(e - D * 0.75, sc);
        float holes = min(length(vec2(f, e - D * 0.75 - z * 0.2)) - z * 0.13, length(vec2(abs(f) - z * 0.5, e - D * 0.72)) - z * 0.16);
        for (int k = -2; k <= 2; k++) { float a = float(k) * 0.55; holes = min(holes, length(vec2(f, e - D * 0.75) - vec2(sin(a), cos(a)) * z * 0.4) - z * 0.055); }
        vec2 g = vec2(mod(s, z * 0.4) - z * 0.2, mod(e, z * 0.4) - z * 0.2); holes = min(holes, max(length(g) - z * 0.1, e - D * 0.55));
        lay(acc, max(body, -holes), c1, px);
        lay(acc, abs(e - D * 0.64) - 0.0035, c2, px); lay(acc, abs(sc + 0.007) - 0.0022 + step(sc, -0.02) + step(e, D * 0.75), c2, px);
    } else if (st == 2) {                                             // thorn vines with little roses
        for (int k = 0; k < 2; k++) {
            float fk = float(k), y = D * (0.45 + 0.28 * fk) + 0.028 * sin(s * 17.0 / p_size + fk * 2.6 + side * 2.0 + t * 0.7) + 0.012 * sin(s * 41.0 + fk);
            lay(acc, abs(e - y) - 0.007 + 0.002 * fk, c1 * (1.0 - 0.25 * fk), px);
            float w = f + z * 0.25 * (fk - 0.5), dir = mod(id + fk, 2.0) * 2.0 - 1.0;
            float thorn = c_tri(vec2(w, (e - y) * dir), vec2(-0.011, 0.0), vec2(0.011, 0.0), vec2(0.008, 0.032));
            lay(acc, thorn, c1 * 0.8, px);
        }
        if (h > 0.62) { vec2 q = vec2(f, e - D * (0.4 + 0.4 * h2)); float r = length(q), a = atan(q.y, q.x) + h2 * 6.0;
            lay(acc, r - z * 0.3 - 0.004 * sin(a * 5.0), c2 * 0.7, px);
            lay(acc, r - z * 0.21, c2, px); lay(acc, max(abs(r - z * 0.13 - a * z * 0.012) - 0.0025, r - z * 0.22), c2 * 0.5, px); }
    } else if (st == 3) {                                             // chains
        float y = D * 0.55 + 0.006 * sin(id * 1.7 + t * 2.0);
        for (int k = -1; k <= 1; k++) {
            float cid = id + float(k); vec2 q = vec2(s - (cid + 0.5) * z, e - y);
            bool flat_ = mod(cid, 2.0) < 0.5;
            float d = flat_ ? abs(c_seg(q, vec2(-z * 0.4, 0.0), vec2(z * 0.4, 0.0)) - z * 0.3) - z * 0.09 : c_seg(q, vec2(-z * 0.34, 0.0), vec2(z * 0.34, 0.0)) - z * 0.1;
            vec3 m = mix(c2, c1, sat(0.55 - q.y / z * 1.3)) + 0.5 * exp(-pow((q.y / z + (flat_ ? 0.3 : 0.05)) * 14.0, 2.0));
            lay(acc, d - 0.003, c2 * 0.4, px); lay(acc, d, m, px);
        }
    } else if (st == 4 || st == 13 || st == 5 || st == 20 || st == 17) { // scattered shapes, denser at the edge
        if (st == 4 || st == 20) lay(acc, e - D * (st == 4 ? 0.14 : 0.62) - 0.008 * abs(sin(s / z * PI)), st == 4 ? c1 * 0.8 : c1, px);
        if (st == 20) { vec2 g = vec2(mod(s + z * 0.25 * step(0.5, mod(floor(e / (z * 0.45)), 2.0)), z * 0.5) - z * 0.25, mod(e, z * 0.45) - z * 0.225);
            lay(acc, max(length(g) - z * 0.1, e - D * 0.55), c2, px); lay(acc, abs(e - D * 0.7) - 0.003, c1, px); }
        else for (int row = 1; row >= 0; row--) for (int k = -1; k <= 1; k++) {
            float cid = id + float(k); vec2 hs = hash22(vec2(cid, side * 13.0 + float(row) * 5.0 + 1.0));
            float r = z * (row == 0 ? 0.3 + 0.28 * hs.x : 0.16 + 0.2 * hs.x);
            vec2 q = vec2(s - (cid + 0.2 + 0.6 * hs.y + 0.3 * float(row)) * z, e - D * (row == 0 ? 0.15 + 0.4 * hs.x : 0.65 + 0.55 * hs.y));
            q.y += 0.006 * sin(t * 2.0 + cid + float(row) * 2.0);
            q = rot((hs.y - 0.5) * 1.2 + 0.15 * sin(t + cid)) * q / r;
            vec3 c = mod(cid + float(row), 3.0) < 0.5 ? c2 : c1;
            if (st == 4) { float d = b_heart(q) * r; lay(acc, d - 0.004, mod(cid + float(row), 3.0) < 0.5 ? c1 : c2, px); lay(acc, d, c, px); }
            else if (st == 5) { float tw = 0.75 + 0.25 * sin(t * 4.0 + cid * 2.0 + float(row));
                float d = (hs.x > 0.5 ? b_star(q, 5.0, 0.45) : b_star(q / tw, 4.0, 0.2) * tw) * r; lay(acc, d - 0.003, c1 * 0.55, px); lay(acc, d, c, px); }
            else if (st == 13) { float d = length((q - vec2(0.0, 0.28)) * vec2(0.9, 1.1)) - 0.5;
                for (int i = 0; i < 4; i++) { float a = (float(i) - 1.5) * 0.62; d = min(d, length(q - vec2(sin(a) * 0.85, -cos(a) * 0.72 + 0.1)) - 0.24); }
                if (row == 0 || hs.y > 0.4) { lay(acc, d * r - 0.004, c2, px); lay(acc, d * r, c1, px); } }
            else { float d = (length(q) - 1.0) * r; float a = sat(0.5 - d / px); float rim = smoothstep(0.55, 1.0, length(q));
                float al = a * (0.18 + 0.65 * rim); acc = acc * (1.0 - al) + vec4(c1 * al, al);
                lay(acc, (length(q - vec2(-0.38, -0.42)) - 0.2) * r, c2, px); }
        }
    } else if (st == 6) {                                             // ribbons & bows
        float y = D * 0.42 + D * 0.22 * abs(sin(s / (z * 4.0) * PI));
        lay(acc, abs(e - y) - 0.011, c1, px); lay(acc, abs(e - y) - 0.0025, c2, px);
        float zz = z * 4.0, ff = s - floor(s / zz + 0.5) * zz; vec2 q = vec2(ff, e - D * 0.45) / (z * 0.85);
        float w = 0.08 * sin(t * 2.0 + floor(s / zz + 0.5));
        vec2 m = vec2(abs(q.x), q.y);
        float tails = c_tri(rot(-w) * m, vec2(0.05, 0.0), vec2(0.75, 1.15), vec2(0.28, 1.3)) - 0.06;
        float loops = c_ell(rot(-0.3) * (m - vec2(0.55, -0.12)), vec2(0.6, 0.38));
        lay(acc, (tails - 0.08) * z * 0.85, c1 * 0.5, px); lay(acc, tails * z * 0.85, c1 * 0.85, px);
        lay(acc, (loops - 0.08) * z * 0.85, c1 * 0.5, px); lay(acc, loops * z * 0.85, c1, px);
        lay(acc, c_ell(rot(-0.3) * (m - vec2(0.62, -0.14)), vec2(0.3, 0.12)) * z * 0.85, mix(c1, c2, 0.55), px);
        lay(acc, (length(q) - 0.28) * z * 0.85, c1 * 0.5, px); lay(acc, (length(q) - 0.21) * z * 0.85, c1, px);
    } else if (st == 7) {                                             // cloud puffs
        for (int row = 1; row >= 0; row--) {
            float d = e - D * (row == 1 ? 0.45 : 0.2);
            for (int k = -2; k <= 2; k++) { float cid = id + float(k); vec2 hs = hash22(vec2(cid, side * 7.0 + float(row) * 19.0));
                vec2 q = vec2(s - (cid + 0.5 + 0.4 * float(row)) * z, e - D * (row == 1 ? 0.45 : 0.2));
                d = min(d, length(q) - z * (0.5 + 0.4 * hs.x) * (1.0 + 0.07 * sin(t * 2.0 + cid * 2.0 + float(row)))); }
            vec3 c = row == 1 ? mix(c1, c2, 0.65) : c1; lay(acc, d - 0.004, c2 * 0.75, px); lay(acc, d, c, px);
        }
    } else if (st == 8) {                                             // scratchy ink
        float jit = floor(t * 4.0);
        float len = D * (0.35 + 1.3 * pow(noise(vec2(s * 90.0 / p_size, jit * 3.1 + side)), 2.0)) * (0.6 + 0.8 * noise(vec2(s * 9.0, side + jit)));
        float hair = noise(vec2(s * 520.0 + e * 60.0, side * 5.0 + jit));
        lay(acc, e - D * 0.3 * noise(vec2(s * 25.0, jit)) - len * hair * hair * 1.5, c1, px * 2.0);
    } else if (st == 9) {                                             // screentone dots
        float g = 0.014 * p_size; vec2 q = rot(0.6) * vec2(s + side * 0.3, e); vec2 cell = fract(q / g) - 0.5;
        float amount = 1.0 - smoothstep(D * 0.2, D * 2.0, e);
        lay(acc, (length(cell) - amount * 0.72) * g, c1, px);
        lay(acc, e - D * 0.14, c1, px);
    } else if (st == 10) {                                            // flames
        for (int k = 0; k < 3; k++) { float fk = float(k);
            float nz = fbm(vec2(s * 13.0 / p_size + side * 7.0 + fk * 3.0 + sin(e * 20.0 - t * 3.0) * 0.35, e * 9.0 - t * 4.0 - fk));
            float len = D * (1.5 - 0.42 * fk) * (0.1 + 1.8 * nz * nz);
            lay(acc, e - len, k == 0 ? c1 * 0.75 : k == 1 ? c1 : c2, px * 2.0); }
    } else if (st == 11) {                                            // waves
        for (int k = 2; k >= 0; k--) { float fk = float(k), w = s / z * PI + t * (1.5 - 0.4 * fk) * (mod(fk, 2.0) * 2.0 - 1.0) + fk * 2.1;
            float y = D * (0.3 + 0.3 * fk) + z * 0.22 * sin(w) + z * 0.1 * sin(w * 2.0 + 1.0);
            lay(acc, e - y - 0.006, c2, px); lay(acc, e - y, mix(c1, c2, fk * 0.28), px); }
    } else if (st == 12) {                                            // checkers
        float g = z * 0.5; float row = floor(e / g);
        if (e < g * max(1.0, floor(D / g + 0.5))) acc = vec4(mod(floor((s + t * g) / g) + row, 2.0) < 0.5 ? c1 : c2, 1.0);
        lay(acc, abs(e - g * max(1.0, floor(D / g + 0.5)) - g * 0.25) - g * 0.08, c1, px);
    } else if (st == 14) {                                            // cat ears on top, paws elsewhere
        float body = e - D * 0.4; lay(acc, body - 0.005, c2, px); lay(acc, body, c1, px);
        float zz = z * 3.5; float nn = max(1.0, floor(L / zz)); zz = L / nn;
        float ci = floor(s / zz), ff = s - (ci + 0.5) * zz;
        float peek = D * 0.4 + z * (0.22 + 0.16 * sin(t * 2.0 + ci * 2.4 + side));
        for (int k = -1; k <= 1; k += 2) { vec2 q = vec2(ff - float(k) * z * 0.62, e - peek);
            float paw = c_ell(q, vec2(z * 0.34, z * 0.42)); lay(acc, paw - 0.004, c2 * 0.6, px); lay(acc, paw, c1 * 1.15, px);
            lay(acc, c_ell(q - vec2(0.0, -z * 0.02), vec2(z * 0.14, z * 0.12)), c2, px);
            for (int i = -1; i <= 1; i++) lay(acc, length(q - vec2(float(i) * z * 0.17, z * 0.24 - abs(float(i)) * z * 0.06)) - z * 0.065, c2, px); }
    } else if (st == 16) {                                            // icicles
        lay(acc, e - D * 0.22 - 0.008 * sin(s * 30.0), c2, px);
        for (int k = -1; k <= 1; k++) { float cid = id + float(k); vec2 hs = hash22(vec2(cid, side + 3.0));
            vec2 q = vec2(s - (cid + 0.2 + 0.6 * hs.x) * z, e); float len = D * (0.4 + 1.5 * hs.y * hs.y), w = z * (0.2 + 0.25 * hs.x);
            float d = max(abs(q.x) - w * sat(1.0 - q.y / len), q.y - len);
            vec3 c = mix(c1, c2, sat(0.5 - q.x / w) * 0.9) + exp(-pow((q.x / w + 0.35) * 6.0, 2.0)) * 0.5;
            lay(acc, d - 0.0025, c1 * 0.6, px); lay(acc, d, c, px);
            float tw = pow(sat(sin(t * 3.0 + cid * 4.0)), 8.0); vec2 g = q - vec2(0.0, len);
            lay(acc, (abs(g.x) * abs(g.y) * 900.0 + length(g) - 0.016 * tw) + step(tw, 0.05), vec3(1.0), px); }
    } else if (st == 18) {                                            // gothic arches
        float zz = z * 2.0, ff = abs(mod(s, zz) - zz * 0.5);
        float arch = length(vec2(ff + zz * 0.28, max(e - D * 0.55, 0.0))) - zz * 0.74;
        float solid = e < D * 0.55 ? -1.0 : arch;
        float win = e < D * 0.55 ? max(ff - zz * 0.3, D * 0.25 - e) : arch + zz * 0.16;
        lay(acc, max(solid, -win), c1, px); lay(acc, abs(win - 0.006) - 0.002, c2, px);
        lay(acc, length(vec2(mod(s, zz) - zz * 0.5, e - D * 0.12)) - z * 0.12, c2, px);
    } else if (st == 21) {                                            // Christmas garland
        float zz = z * 5.0, sag = sin(fract(s / zz) * PI), y = D * (0.28 + 0.45 * sag);
        float needle = noise(vec2((s + e * 0.8) * 210.0, side)) * 0.5 + noise(vec2((s - e * 0.8) * 210.0, side + 4.0)) * 0.5;
        float d = abs(e - y) - z * 0.55 * (0.45 + needle);
        lay(acc, d, c1 * (0.6 + 0.9 * needle), px * 1.5);
        float bz = z * 0.9, bi = floor(s / bz), bf = s - (bi + 0.5) * bz; float by = D * (0.28 + 0.45 * sin(fract((bi + 0.5) * bz / zz) * PI));
        float bh = hash11(bi + side * 17.0);
        if (bh > 0.45) { vec2 q = vec2(bf, e - by - z * 0.15); vec3 c = hsv2rgb(vec3(floor(fract(bh * 7.0) * 5.0) / 5.0, 0.75, 1.0));
            float on_ = 0.65 + 0.35 * step(0.0, sin(t * 4.0 + bh * 40.0));
            float al = 0.55 * on_ * exp(-dot(q, q) / (z * z * 0.12)); acc = acc * (1.0 - al) + vec4(c * al, al);
            lay(acc, length(q) - z * 0.17, c * on_, px); lay(acc, length(q + vec2(0.05, 0.05) * z) - z * 0.05, vec3(1.0), px); }
        float ff = s - floor(s / zz + 0.5) * zz; vec2 m = vec2(abs(ff), e - D * 0.3) / z;
        lay(acc, (c_ell(rot(-0.35) * (m - vec2(0.55, -0.05)), vec2(0.6, 0.34))) * z, c2, px);
        lay(acc, c_tri(m, vec2(0.0, 0.0), vec2(0.75, 1.3), vec2(0.2, 1.4)) * z, c2 * 0.8, px);
        lay(acc, (length(m) - 0.25) * z, c2 * 1.1, px);
    }
    return acc;
}
vec4 corner_piece(vec2 q, float px, float t) {              // q: from the corner, inward
    float D = 0.11 * p_depth, z = 0.075 * p_size; vec4 acc = vec4(0.0); vec3 c1 = p_color, c2 = p_color2;
    if (p_style == 15) {                                      // washi tape across the corner
        for (int k = 0; k < 2; k++) { float fk = float(k);
            vec2 w = rot(PI * 0.25 + 0.14 * fk) * (q - vec2(D * (0.62 + 0.75 * fk), D * (0.62 + 0.1 * fk)));
            vec2 half_ = vec2(D * (1.35 - 0.6 * fk), z * (0.42 - 0.12 * fk));
            float d = max(abs(w.x) - half_.x - 0.006 * abs(fract(w.y * 70.0) - 0.5), abs(w.y) - half_.y);
            vec3 c = k == 0 ? mix(c1, c2, step(0.5, fract((w.x + w.y) / (z * 0.55)))) : mix(c2, vec3(1.0), 0.4 * step(length(vec2(fract(w.x / (z * 0.4)) - 0.5, w.y / (z * 0.4))), 0.22));
            float al = sat(0.5 - d / px) * 0.86; acc = acc * (1.0 - al) + vec4(c * (0.94 + 0.1 * noise(w * 300.0)) * al, al); }
    } else {                                                  // curly corners with a double line
        float e = min(q.x, q.y);
        lay(acc, abs(e - D * 0.2) - 0.0045, c1, px); lay(acc, abs(e - D * 0.34) - 0.0018, c2, px);
        vec2 m = q.x > q.y ? q.yx : q;                          // mirrored about the diagonal
        float d = 1e3;
        for (int k = 0; k < 3; k++) { float fk = float(k); float R = D * (0.55 - 0.13 * fk) * p_size;
            vec2 at = vec2(D * 0.6, D * (0.75 + 1.05 * fk * p_size)); vec2 w = m - at; float a = atan(w.y, w.x) + fk * 1.3 + 0.2 * sin(t), r = length(w);
            float turn = a / TAU; float spiral = abs(fract(r / (R * 0.38) - turn) - 0.5) * R * 0.38;
            d = min(d, max(spiral - 0.0035, r - R)); }
        lay(acc, d - 0.002, c1 * 0.6, px); lay(acc, d, c2, px);
        lay(acc, length(q - vec2(D * 0.62)) - z * 0.22, c1, px); lay(acc, length(q - vec2(D * 0.62)) - z * 0.1, c2, px);
    }
    return acc;
}
vec4 whole(vec2 uv, float t) {
    float A = aspect(), px = 1.0 / u_res.y, D = 0.11 * p_depth;
    float slide = p_appear > 0.0 ? smoothstep(0.0, 1.0, sat(u_time / p_appear)) : 1.0;
    float back = (1.0 - slide) * D * 2.6;
    vec2 p = vec2(uv.x * A, uv.y);
    if (p_style == 15 || p_style == 19) {
        vec2 q = min(p, vec2(A, 1.0) - p) + back;
        bool top = uv.y < 0.5, left = uv.x < 0.5;
        if (p_sides == 4 && !top) return vec4(0.0); if (p_sides == 5 && top) return vec4(0.0);
        return corner_piece(q, px, t);
    }
    vec4 acc = vec4(0.0);
    for (int side = 0; side < 4; side++) {
        bool across = side < 2;                                  // 0 top, 1 bottom, 2 left, 3 right
        if (p_sides == 1 && !across) continue; if (p_sides == 2 && across) continue;
        if (p_sides == 4 && side != 0) continue; if (p_sides == 5 && side != 1) continue;
        float s = across ? p.x : p.y, L = across ? A : 1.0;
        float e = side == 0 ? p.y : side == 1 ? 1.0 - p.y : side == 2 ? p.x : A - p.x;
        e += back;
        if (p_sides == 3) e += max(0.0, min(s, L - s) - 0.3) * 0.75;
        if (e > D * 3.0 + 0.12) continue;
        vec4 b = border(s, e, L, float(side), px, t);
        acc = acc * (1.0 - b.a) + b;
    }
    return acc;
}
vec3 effect(vec2 uv) {
    float t = t_speed * TAU;
    vec3 c = tex(uv);
    vec4 b = whole(uv, t);
    if (p_shade > 0.0 && b.a < 0.99) {
        vec2 o = vec2(0.012 / aspect(), 0.012);
        float sh = 0.0; sh += whole(uv - o, t).a; sh += whole(uv + o, t).a; sh += whole(uv + vec2(o.x, -o.y), t).a; sh += whole(uv + vec2(-o.x, o.y), t).a;
        c *= 1.0 - 0.14 * p_shade * sh * p_opacity;
    }
    return c * (1.0 - b.a * p_opacity) + b.rgb * p_opacity;
}
