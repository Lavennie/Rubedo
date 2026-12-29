void put(inout vec3 c, float d, vec3 col, float px) { c = mix(c, col, sat(0.5 - d / px)); }
void ink(inout vec3 c, float d, vec3 col, float px, float lw) { put(c, d - lw, col * 0.22 + vec3(0.04), px); put(c, d, col, px); }
void shine_(inout vec3 c, float d, vec3 col, float k) { c += col * k * exp(-max(d, 0.0) * 14.0); }
vec3 effect(vec2 uv) {
    float t = t_speed * TAU, since = u_time - p_start, px = 1.3 / u_res.y, A = aspect();
    vec3 base = tex(uv);
    if (since < 0.0) return base;
    float R = max(p_radius, 0.01);
    vec2 centre = vec2(p_center_x, p_center_y);
    vec2 p = (uv - centre) * vec2(A, 1.0);
    vec2 q = p / R; float qpx = px / R;
    vec3 c = base, c1 = p_color, c2 = p_color2;
    float in_ = smoothstep(0.0, 0.6, since);
    int k = p_kind;
    if (k == 0) {                                                  // UFO abduction: what is in the circle floats up
        float lift = smoothstep(0.8, 4.0, since) * p_amount * centre.y * 0.9;
        float hole = length(p) - R;
        if (lift > 0.001) {                                        // fill the hole left behind from its surroundings
            float a = atan(p.y, p.x); vec3 fill_ = vec3(0.0);
            for (int i = -2; i <= 2; i++) { vec2 o = vec2(cos(a + float(i) * 0.35), sin(a + float(i) * 0.35)) * R * 1.12; fill_ += tex(centre + o / vec2(A, 1.0)); }
            put(c, hole, mix(fill_ / 5.0, vec3(0.0), 0.12), px * 8.0);
        }
        float top = -centre.y + 0.14;                              // ship height, relative to the spot
        float ship_y = mix(-centre.y - 0.25, top, smoothstep(0.0, 1.0, in_));
        float h = sat((p.y - ship_y) / max(-ship_y + R, 0.01));
        float w = mix(R * 0.3, R * 1.25, h);
        float beam = smoothstep(w, w * 0.6, abs(p.x)) * step(ship_y, p.y) * step(p.y, R) * smoothstep(0.5, 1.0, since);
        c += c1 * beam * (0.3 + 0.12 * sin(p.y * 60.0 + t * 9.0) + 0.25 * pow(abs(p.x) / max(w, 0.001), 4.0));
        vec2 m = p + vec2(sin(t * 2.3) * 0.012, lift);
        if (lift > 0.001 && length(m) < R) c = mix(c, tex(centre + m / vec2(A, 1.0)) + c1 * 0.18, sat((R - length(m)) / (R * 0.12)));
        vec2 s = (p - vec2(sin(t * 1.3) * 0.02, ship_y + sin(t * 3.0) * 0.008)) / max(R * 1.3, 0.09); float spx = px / max(R * 1.3, 0.09);
        ink(c, max(c_ell(s - vec2(0.0, -0.12), vec2(0.42, 0.42)), s.y + 0.02), mix(c1, vec3(1.0), 0.35), spx, 0.035);
        ink(c, c_ell(s - vec2(0.0, -0.17), vec2(0.17, 0.2)), vec3(0.45, 0.85, 0.35), spx, 0.025);
        put(c, c_ell(vec2(abs(s.x) - 0.07, s.y + 0.2), vec2(0.045, 0.07)), vec3(0.04), spx);
        ink(c, c_ell(s - vec2(0.0, 0.07), vec2(1.05, 0.25)), c2 * (1.1 - 0.5 * sat(s.y * 3.0)), spx, 0.04);
        for (int i = -3; i <= 3; i++) { float on_ = step(0.0, sin(t * 6.0 + float(i) * 1.7));
            float d = length(s - vec2(float(i) * 0.27, 0.1 - 0.008 * float(i * i))) - 0.065; put(c, d, mix(vec3(1.0, 0.85, 0.2), vec3(1.0), on_ * 0.6), spx); shine_(c, d * 3.0, vec3(1.0, 0.8, 0.2), 0.25 * on_); }
    } else if (k == 1) {                                           // balloons tied to the spot
        int n = 3 + int(p_amount * 9.0);
        float rise = 1.0 - pow(1.0 - sat(since / 1.8), 3.0);
        for (int i = 0; i < n; i++) {
            vec2 h = hash22(vec2(float(i), 5.0));
            vec2 at = vec2((h.x - 0.5) * 2.6, -1.9 - 1.5 * h.y) + vec2(sin(t * 1.3 + float(i)) * 0.12, cos(t * 1.7 + float(i) * 2.0) * 0.07);
            at.y += (1.0 - rise) * (6.0 + 3.0 * h.x);
            vec2 knot = at + vec2(0.0, 0.56);
            float along = sat((q.y - knot.y) / max(-knot.y, 0.01));
            float sx = mix(knot.x, 0.0, along) + sin(along * 9.0 + float(i) + t * 2.0) * 0.06 * sin(along * PI);
            put(c, max(abs(q.x - sx) - 0.008, max(knot.y - q.y, q.y)), vec3(0.93), qpx);
            vec3 col = hsv2rgb(vec3(rgb2hsv(c1).x + hash11(float(i) * 3.7) * step(0.5, p_amount) + float(i) * 0.13, 0.72, 1.0));
            vec2 w = q - at;
            ink(c, c_tri(w, vec2(-0.09, 0.57), vec2(0.09, 0.57), vec2(0.0, 0.44)), col * 0.8, qpx, 0.015);
            ink(c, c_ell(w, vec2(0.42, 0.51)), col * (1.08 - 0.4 * sat(length(w - vec2(-0.15, -0.18)))), qpx, 0.022);
            put(c, c_ell(rot(0.6) * (w - vec2(-0.17, -0.22)), vec2(0.07, 0.13)), mix(col, vec3(1.0), 0.75), qpx);
        }
    } else if (k == 2) {                                           // laser eyes
        float charge = sat(since / 0.7), fire = smoothstep(0.7, 0.85, since);
        vec2 r = rot(-radians(p_angle)) * q; vec2 dir = vec2(1.0, 0.45 * p_amount);
        for (int i = -1; i <= 1; i += 2) {
            vec2 eye = vec2(float(i) * 0.5, 0.0); vec2 w = r - eye;
            vec2 d_ = normalize(dir);
            float along = dot(w, d_), side = abs(w.x * d_.y - w.y * d_.x);
            float len = fire * min(30.0, (since - 0.7) * 40.0);
            if (len > 0.0) { float dist = length(w - d_ * clamp(along, 0.0, len));
                float flick = 0.85 + 0.25 * noise(vec2(along * 6.0 - t * 30.0, float(i)));
                c += c1 * exp(-dist * 9.0 / flick) * 1.1; c = mix(c, c2, sat(1.0 - (dist - 0.035 * flick) / 0.04)); }
            float flare = length(w) ; c += c1 * charge * (0.06 / (flare + 0.05)) * (0.8 + 0.2 * sin(t * 20.0));
            c += c2 * charge * exp(-abs(w.y) * 60.0) * exp(-abs(w.x) * 4.0);
            put(c, flare - 0.07 * charge, c2, qpx);
        }
    } else if (k == 3) {                                           // anime waterfall tears
        float flow = smoothstep(0.0, 1.2, since);
        for (int i = -1; i <= 1; i += 2) {
            vec2 w = q - vec2(float(i) * 0.55, 0.0);
            float fall = max(w.y, 0.0);
            float x = w.x - float(i) * (0.12 * fall + 0.06 * sqrt(fall)) - 0.03 * sin(w.y * 7.0 - t * 9.0) * sat(fall);
            float wide = 0.17 + 0.07 * fall + 0.3 * p_amount * 0.3;
            float len = flow * (1.0 - centre.y) / R + 0.05;
            float d = max(abs(x) - wide, max(-w.y, w.y - len));
            d = min(d, length(vec2(x, w.y)) - wide);
            float streak = noise(vec2(x * 26.0, w.y * 3.0 - t * 7.0));
            vec3 water = mix(c1, c2, smoothstep(0.5, 0.75, streak));
            water = mix(water, c2, sat(1.0 - (-d) / 0.035));
            c = mix(c, water, sat(0.5 - d / qpx) * 0.88);
            put(c, abs(d) - 0.012, c1 * 0.55, qpx);
            if (flow > 0.9) for (int j = 0; j < 9; j++) { float f = fract(t * 0.9 + float(j) * 0.111 + float(i) * 0.05); vec2 h = hash22(vec2(float(j), float(i) + 3.0));
                vec2 at = vec2(float(i) * (0.55 + 0.12 * len) + (h.x - 0.5) * 1.6 * f, len - 4.0 * f * (1.0 - f) * (0.3 + 0.5 * h.y));
                ink(c, length(q - at) - 0.07 * (1.0 - f), c2, qpx, 0.012); }
        }
    } else if (k == 4) {                                           // a rain cloud that follows one spot
        float wet = smoothstep(0.6, 1.4, since);
        vec2 sway = vec2(sin(t * 0.8) * 0.12, sin(t * 1.9) * 0.04);
        vec2 w = q - sway - vec2(0.0, -1.0 - (1.0 - in_) * 4.0);
        float shade = exp(-pow(q.x * 0.9, 4.0)) * smoothstep(-1.0, -0.4, q.y) * smoothstep(2.0, 0.8, q.y);
        c = mix(c, c * vec3(0.55, 0.62, 0.82), shade * wet * 0.8);
        vec2 g = vec2((q.x - sway.x) * 7.0, q.y); float col = floor(g.x); float h = hash11(col * 3.1);
        float fy = fract(g.y * 0.9 - t * (1.6 + h) + h * 9.0);
        float drop = max(abs(fract(g.x) - 0.5) / 7.0 - 0.012, abs(fy - 0.5) / 0.9 - 0.13);
        if (abs(q.x - sway.x) < 0.95 && q.y > -0.8 && q.y < 1.4 && h < 0.35 + 0.65 * p_amount) c = mix(c, c2, sat(0.5 - drop / qpx) * wet * 0.85);
        float d = c_ell(w, vec2(1.0, 0.36));
        d = min(d, length(w - vec2(-0.45, -0.18)) - 0.38); d = min(d, length(w - vec2(0.15, -0.3)) - 0.48); d = min(d, length(w - vec2(0.6, -0.1)) - 0.32);
        ink(c, d, c1 * (1.05 - 0.45 * sat(w.y + 0.3)) + 0.04 * fbm(w * 4.0 + t * 0.2), qpx, 0.035);
        float flash = step(0.93, noise(vec2(t * 3.0, 4.0))) * wet;
        vec2 b = w - vec2(0.25, 0.3);
        float bolt = min(c_tri(b, vec2(-0.05, 0.0), vec2(0.2, 0.0), vec2(-0.12, 0.42)), c_tri(b, vec2(-0.08, 0.3), vec2(0.12, 0.26), vec2(-0.12, 0.8)));
        put(c, mix(1.0, bolt, flash), vec3(1.0, 0.92, 0.3), qpx); shine_(c, bolt, vec3(1.0, 0.9, 0.4), 0.35 * flash);
        float frown = max(abs(length(w - vec2(0.0, 0.2)) - 0.14) - 0.025, w.y - 0.14);
        put(c, min(frown, c_ell(vec2(abs(w.x) - 0.27, w.y + 0.06), vec2(0.06, 0.08))), vec3(0.08, 0.06, 0.12), qpx);
    } else if (k == 5) {                                           // a rainbow pours out of the spot
        vec2 r = rot(-radians(p_angle)) * q;
        float x = r.x, len = min(12.0, since * 3.5);
        float y = r.y - (0.16 * x * x) - 0.09 * sin(x * 3.0 - t * 6.0) * sat(x);
        float w = 0.12 + (0.2 + 0.3 * p_amount) * sat(x / 2.5) + 0.04 * sin(x * 7.0 - t * 11.0) * sat(x);
        float d = max(abs(y) - w, max(-x, x - len));
        d = min(d, length(vec2(x - len, y)) - w * 1.08 + step(len, 0.01));
        float band = floor(sat(y / (2.0 * w) + 0.5) * 6.0);
        vec3 col = hsv2rgb(vec3(band * 0.13, 0.85, 1.0));
        col += 0.25 * step(0.72, noise(vec2(x * 3.0 - t * 9.0, y * 22.0)));
        ink(c, d, col, qpx, 0.03);
        for (int j = 0; j < 14; j++) { vec2 h = hash22(vec2(float(j), 2.0)); float f = fract(t * 0.35 + h.x);
            float sx = f * len; vec2 at = vec2(sx, 0.16 * sx * sx + (h.y - 0.5) * (0.6 + sx * 0.3));
            vec2 g = abs(r - at) / (0.14 * sin(f * PI) + 0.001);
            put(c, (pow(g.x, 0.5) + pow(g.y, 0.5) - 1.0) * 0.08, vec3(1.0, 0.98, 0.8), qpx); }
    } else if (k == 6) {                                           // a bite out of the picture
        int bites = since < 0.0 ? 0 : min(3, 1 + int(since / 0.55));
        vec2 r = rot(-radians(p_angle)) * q; float d = 1e3;
        for (int b = 0; b < bites; b++) {
            vec2 o = b == 0 ? vec2(0.0) : b == 1 ? vec2(-0.75, 0.45) : vec2(0.7, 0.6);
            float e = length(r - o) - 0.72;
            for (int i = 0; i < 13; i++) { float a = float(i) * TAU / 13.0 + float(b); e = min(e, length(r - o - vec2(cos(a), sin(a)) * 0.72) - 0.17); }
            d = min(d, e);
        }
        float gap = 0.5 - 0.5 * step(0.5, mod(floor(uv.x * A * 18.0) + floor(uv.y * 18.0), 2.0));
        vec3 behind = c1 * (0.55 + 0.25 * gap) * (0.6 + 0.4 * sat(d * -2.0));
        behind *= 1.0 - 0.5 * sat(1.0 - length(vec2(d, 0.0)) / 0.12);
        put(c, d - 0.06, c2 * (0.9 + 0.2 * noise(q * 30.0)), qpx);
        put(c, d, behind, qpx);
        for (int j = 0; j < 18; j++) { vec2 h = hash22(vec2(float(j), 8.0)), h2 = hash22(vec2(float(j), 18.0)); float f = since - 0.55 * floor(h2.x * float(bites));
            if (f < 0.0 || f > 1.4) continue;
            vec2 at = (h - 0.5) * 1.3 + vec2((h2.y - 0.5) * 1.6 * f, 2.4 * f * f - 0.8 * f);
            ink(c, c_ell(rot(f * 8.0 + h.x * 6.0) * (q - at), vec2(0.09, 0.06)), c2, qpx, 0.012); }
    } else if (k == 7) {                                           // paw prints walking across
        vec2 dir = rot(radians(p_angle)) * vec2(1.0, 0.0), side = vec2(-dir.y, dir.x);
        float along = dot(q, dir), off = dot(q, side);
        float step_ = 0.62, now = since * 2.4;
        float id = floor(along / step_ + 0.5);
        for (int j = -1; j <= 1; j++) {
            float i = id + float(j); float born = i + 1.0 / step_ * 2.5;
            if (i < -3.0 / step_ || born > now) continue;
            float foot = mod(i, 2.0) * 2.0 - 1.0;
            vec2 w = vec2(off - foot * 0.3 - 0.12 * sin(i * 0.5), -(along - i * step_));
            float fade = sat((14.0 - (now - born)) / 4.0);
            float d = c_ell(w - vec2(0.0, 0.07), vec2(0.17, 0.14));
            for (int n = 0; n < 4; n++) { float a = (float(n) - 1.5) * 0.6; d = min(d, c_ell(w - vec2(sin(a) * 0.25, -cos(a) * 0.23 + 0.05), vec2(0.07, 0.085))); }
            c = mix(c, c1, sat(0.5 - d / qpx) * fade * (0.6 + 0.4 * p_amount) * sat((now - born) * 3.0));
        }
    } else if (k == 8) {                                           // an aquarium: fish swim across
        c = mix(c, c * vec3(0.7, 0.92, 1.1) + c2 * 0.08, 0.6 * in_);
        float caustic = pow(sat(1.0 - abs(noise(vec2(uv.x * A, uv.y) * 7.0 + t * 0.5) - noise(vec2(uv.x * A, uv.y) * 9.0 - t * 0.4)) * 3.0), 5.0);
        c += caustic * 0.14 * (1.0 - uv.y) * in_;
        int n = 3 + int(p_amount * 14.0);
        for (int i = 0; i < n; i++) {
            vec2 h = hash22(vec2(float(i), 12.0)), h2 = hash22(vec2(float(i), 40.0));
            float dir = h2.x > 0.5 ? 1.0 : -1.0, S = R * (0.25 + 0.45 * h2.y);
            float x = fract(h.x + dir * t * (0.02 + 0.03 * h2.y)) * (A + 0.6) - 0.3;
            float y = 0.08 + 0.84 * h.y + 0.025 * sin(t * 2.0 + float(i) * 3.0);
            vec2 w = (vec2(uv.x * A, uv.y) - vec2(x, y)) / S; w.x *= -dir; float wpx = px / S;
            if (max(abs(w.x), abs(w.y)) > 1.6) continue;
            w.y -= 0.1 * sin(w.x * 2.5 - t * 8.0 + float(i)) * sat(w.x);
            vec3 col = mix(c1, hsv2rgb(vec3(hash11(float(i) * 9.0), 0.75, 1.0)), step(0.33, h.x));
            float tail = c_tri(w, vec2(0.45, 0.0), vec2(1.15, -0.5), vec2(1.15, 0.5)) - 0.04;
            ink(c, tail, col * 0.85, wpx, 0.05);
            float body = c_ell(w, vec2(0.75, 0.45));
            ink(c, body, col * (1.15 - 0.35 * sat(w.y + 0.3)), wpx, 0.05);
            put(c, max(body, abs(w.x - 0.05) - 0.11), mix(col, vec3(1.0), 0.8), wpx);
            put(c, length(w - vec2(-0.42, -0.08)) - 0.13, vec3(1.0), wpx); put(c, length(w - vec2(-0.45, -0.08)) - 0.075, vec3(0.05), wpx);
        }
        for (int i = 0; i < 26; i++) { vec2 h = hash22(vec2(float(i), 77.0)); float y = 1.1 - fract(h.y + t * (0.02 + 0.03 * h.x)) * 1.2;
            float d = length(vec2(uv.x * A, uv.y) - vec2(h.x * A + 0.012 * sin(t * 3.0 + float(i)), y)) - 0.004 - 0.009 * h.x * h.x;
            c = mix(c, vec3(0.9, 1.0, 1.0), sat(0.5 - (abs(d) - 0.0015) / px) * 0.7 * in_); }
    } else {                                                       // eyes open in the dark
        float dark = smoothstep(0.0, 1.0, since) * (0.55 + 0.4 * p_amount);
        c = mix(c, c2, dark * sat(length(p) / R * 0.8 - 0.35));
        int n = 4 + int(p_amount * 16.0);
        vec2 P_ = vec2(uv.x * A, uv.y);
        for (int i = 0; i < n; i++) {
            vec2 h = hash22(vec2(float(i), 21.0)), h2 = hash22(vec2(float(i), 63.0));
            vec2 at = vec2(h.x * A, h.y);
            if (length(at - centre * vec2(A, 1.0)) < R * 1.4) continue;
            float open_ = smoothstep(0.0, 0.25, since - 0.7 - h2.x * 2.5) * (1.0 - 0.95 * smoothstep(0.94, 0.99, sin(t * 0.8 + h2.y * 40.0)));
            if (open_ <= 0.0) continue;
            float S = 0.022 + 0.03 * h2.y; vec2 w = (P_ - at) / S;
            vec2 m = vec2(abs(w.x) - 1.0, w.y + w.x * sign(w.x) * -0.0);
            m = rot(0.22 * (h2.x - 0.3) * 2.0) * m;
            float d = c_ell(m, vec2(0.7, 0.42 * open_));
            vec3 col = mix(c1, hsv2rgb(vec3(hash11(float(i) * 5.0), 0.8, 1.0)), step(0.7, h.y));
            c += col * 0.35 * exp(-max(d, 0.0) * 4.0) * open_;
            put(c, d, col, px / S);
            vec2 look_ = vec2(centre.x * A - at.x, centre.y - at.y); look_ = look_ / max(length(look_), 0.01) * 0.22;
            put(c, max(c_ell(m - look_ * vec2(1.0, 0.4), vec2(0.13, 0.34)), d), vec3(0.03), px / S);
        }
    }
    return sat(c);
}
