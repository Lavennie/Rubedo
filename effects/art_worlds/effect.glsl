float lum_(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
vec3 soft(vec2 uv, float r) {                                       // edge-keeping blur
    vec3 centre = tex(uv), sum = centre; float w = 1.0; vec2 o = vec2(r / u_res.x, r / u_res.y);
    for (int i = 0; i < 16; i++) { float a = float(i) * 2.39996, k = sqrt((float(i) + 0.5) / 16.0);
        vec3 s = tex(uv + vec2(cos(a), sin(a)) * k * o); float g = exp(-dot(s - centre, s - centre) * 9.0); sum += s * g; w += g; }
    return sum / w;
}
float edge_at(vec2 uv, float r) {
    vec2 o = vec2(r / u_res.x, r / u_res.y);
    float a = lum_(tex(uv + vec2(-o.x, -o.y))), b = lum_(tex(uv + vec2(0.0, -o.y))), c = lum_(tex(uv + vec2(o.x, -o.y)));
    float d = lum_(tex(uv + vec2(-o.x, 0.0))), f = lum_(tex(uv + vec2(o.x, 0.0)));
    float g = lum_(tex(uv + vec2(-o.x, o.y))), h = lum_(tex(uv + vec2(0.0, o.y))), i = lum_(tex(uv + vec2(o.x, o.y)));
    return length(vec2(c + 2.0 * f + i - a - 2.0 * d - g, g + 2.0 * h + i - a - 2.0 * b - c));
}
vec3 toned(vec3 c, float levels, float sat_) { vec3 h = rgb2hsv(c); h.y = sat(h.y * sat_); h.z = (floor(h.z * levels) + 0.6) / levels; return hsv2rgb(vec3(h.xy, sat(h.z))); }
vec3 effect(vec2 uv) {
    float t = t_speed * TAU, A = aspect(), sc = u_scale, S = p_size;
    vec3 base = tex(uv), c = base, c1 = p_color, c2 = p_color2;
    vec2 p = vec2(uv.x * A, uv.y);
    int k = p_style;
    if (k == 0) {
        vec3 s = soft(uv, 9.0 * sc * S); vec3 h = rgb2hsv(s);
        float v = h.z < 0.35 ? 0.3 : h.z < 0.68 ? 0.62 : h.z < 0.9 ? 0.9 : 1.0;
        h.y = sat(h.y * 1.18); c = hsv2rgb(vec3(h.xy, mix(h.z, v, 0.8)));
        c = mix(c, c2, 0.16 * smoothstep(0.75, 1.0, h.z));
        c = mix(c, c1, sat(smoothstep(0.25, 0.7, edge_at(uv, 1.6 * sc)) * p_lines));
    } else if (k == 1) {
        float n = max(1.0, floor(2.0 / S + 0.5));
        vec2 cell = floor(uv * n), q = fract(uv * n);
        float v = lum_(soft(q, 4.0 * sc));
        float which = mod(cell.x + cell.y * n, 4.0) / 4.0;
        vec3 dark = hsv2rgb(rgb2hsv(c1) + vec3(which, 0.0, -0.45)), mid = hsv2rgb(rgb2hsv(c1) + vec3(which, 0.0, 0.0)), light = hsv2rgb(rgb2hsv(c2) + vec3(which, 0.0, 0.0));
        c = v < 0.33 ? dark : v < 0.62 ? mid : light;
        vec2 g = fract(rot(0.5) * p * 75.0) - 0.5;
        c = mix(c, c * 0.72, step(length(g), 0.55 * sat(1.0 - abs(v - 0.62) * 5.0)));
        c = mix(c, c * 0.25, sat(edge_at(q, 2.0 * sc) * 1.6 - 0.5) * p_lines);
        vec2 b = min(q, 1.0 - q) / n * vec2(A, 1.0); if (n > 1.0) c = mix(c, vec3(1.0), step(min(b.x, b.y), 0.006));
    } else if (k == 2) {
        vec2 w = uv + vec2(noise(p * 40.0) - 0.5, noise(p * 40.0 + 9.0) - 0.5) * 0.004;
        vec3 s = soft(w, 7.0 * sc * S); float v = lum_(s);
        vec3 ink_ = c1, paper = c2;
        vec3 flat_ = toned(s, 4.0, 0.75);
        c = mix(flat_, flat_ * paper, 0.6); c = mix(c, ink_, sat((0.42 - v) * 2.2));
        float wave = smoothstep(0.3, 0.45, abs(fract(p.y * 55.0 / S + sin(p.x * 22.0 / S + t) * 0.6) - 0.5));
        c = mix(c, ink_, wave * 0.3 * sat(s.b - max(s.r, s.g) * 0.9 + 0.05) * step(0.4, uv.y));
        c = mix(c, paper, 0.55 * smoothstep(0.55, 0.0, uv.y) * sat(v));
        c *= 0.9 + 0.14 * noise(vec2(p.x * 260.0, p.y * 30.0)) + 0.06 * noise(p * 500.0);
        c = mix(c, ink_ * 0.6, sat(smoothstep(0.22, 0.65, edge_at(w, 1.8 * sc)) * p_lines));
    } else if (k == 3 || k == 12) {
        if (k == 3) {
            float n = 7.0 / S; vec2 g = p * n, cell = floor(g); float best = 9.0, second = 9.0; vec2 id = vec2(0.0), at = vec2(0.0);
            for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) { vec2 o = cell + vec2(i, j), h = hash22(o);
                vec2 pt = o + 0.5 + (h - 0.5) * 0.9 + 0.12 * vec2(sin(t + h.x * 6.0), cos(t * 0.8 + h.y * 6.0));
                vec2 d = abs(g - pt); float m = max(d.x * 0.866 + d.y * 0.5, d.y);
                if (m < best) { second = best; best = m; id = o; at = pt; } else if (m < second) second = m; }
            vec2 h = hash22(id + 7.0); vec2 centre = at / n / vec2(A, 1.0);
            vec2 w = centre + (rot((h.x - 0.5) * 1.1) * ((uv - centre) * vec2(A, 1.0))) / vec2(A, 1.0) * (0.75 + 0.5 * h.y);
            c = toned(soft(w, 3.0 * sc), 5.0, 1.25);
            vec2 dir = rot(h.y * TAU) * vec2(1.0, 0.0);
            c *= 0.82 + 0.32 * sat(dot((p - at / n) * n, dir) + 0.5);
            c = mix(c, c * c2 * 1.1, step(0.7, h.x));
            c *= 0.94 + 0.1 * noise(p * 300.0);
            c = mix(c, c1, sat((1.0 - (second - best) / 0.07) * p_lines));
        } else {
            float n = 9.0 / S; vec2 q = fract(p * n) - 0.5, cell = floor(p * n);
            vec2 bulge = q * q * q * 2.6 + 0.008 * vec2(noise(p * n * 3.0 + t), noise(p * n * 3.0 + 5.0 - t));
            vec2 w = uv - bulge / n / vec2(A, 1.0) * 1.3;
            c = tex(w) * vec3(0.95, 1.0, 1.02);
            float m = max(abs(q.x), abs(q.y));
            c += c1 * (exp(-pow((q.x + q.y + 0.62) * 7.0, 2.0)) * 0.45 + smoothstep(0.36, 0.47, m) * 0.2 * step(q.x + q.y, 0.0));
            c = mix(c, c2, sat(smoothstep(0.44, 0.5, m) * 0.8 * p_lines));
        }
    } else if (k == 4) {
        vec2 flow = vec2(0.0);
        for (int i = 0; i < 6; i++) { vec2 h = hash22(vec2(float(i), 3.0)); vec2 at = vec2(h.x * A, h.y * 0.75); vec2 d = p - at;
            float s = (mod(float(i), 2.0) * 2.0 - 1.0); flow += s * vec2(-d.y, d.x) / max(length(d), 0.01) * exp(-dot(d, d) * 14.0); }
        flow += vec2(1.0, 0.25 * sin(p.x * 6.0)) * 0.35;
        float ang = atan(flow.y, flow.x); vec2 dir = vec2(cos(ang), sin(ang));
        vec3 sum = vec3(0.0); float n_ = 0.0, grain = 0.0;
        for (int i = -7; i <= 7; i++) { vec2 o = p + dir * float(i) * 0.0045 * S;
            sum += tex(o / vec2(A, 1.0)); grain += noise((o + flow * 0.0) * 130.0 / S - dir * t * 2.0); n_ += 1.0; }
        sum /= n_; grain /= n_;
        vec3 h = rgb2hsv(sum); h.y = sat(h.y * 1.35 + 0.08); c = hsv2rgb(h);
        float stroke = (grain - 0.5) * 3.2;
        c = mix(c, c1, sat(-stroke * 0.55) * (0.4 + 0.6 * (1.0 - h.z)));
        c = mix(c, mix(c2, vec3(1.0), 0.3), sat(stroke * 0.5 - 0.05) * (0.3 + h.z * 0.5));
        for (int i = 0; i < 6; i++) { vec2 hh = hash22(vec2(float(i), 3.0)); float d = length(p - vec2(hh.x * A, hh.y * 0.75));
            float ring = 0.5 + 0.5 * sin(d * 220.0 / S - t * 4.0 + grain * 6.0); c += c2 * exp(-d * d * 220.0) * (0.35 + 0.5 * ring) * sat(1.3 - hh.y * 1.6); }
        c = mix(c, c * 0.4, sat(edge_at(uv, 2.0 * sc) - 0.35) * p_lines * 0.7);
    } else if (k == 5) {
        float n = 90.0 / S; vec3 s = soft(uv, 6.0 * sc);
        float zone = floor(lum_(s) * 4.0 + s.r * 2.0 - s.b * 2.0);
        float ang = zone * 1.1 + 0.4;
        vec2 q = rot(ang) * p * n; q.x *= 0.32; q.x += 0.5 * mod(floor(q.y), 2.0);
        vec2 cell = floor(q), f = fract(q) - 0.5; float h = hash11(dot(cell, vec2(17.0, 59.0)));
        float d = length(vec2(max(abs(f.x) - 0.28, 0.0), f.y * 1.05));
        float thread = sat((0.56 - d) * 5.0);
        vec3 col = toned(soft((rot(-ang) * ((cell + 0.5) / vec2(0.32, 1.0) / n)) / vec2(A, 1.0), 2.0 * sc), 7.0, 1.15) * (0.88 + 0.24 * h);
        col *= 0.72 + 0.5 * sat(0.5 - f.y) + 0.22 * pow(sat(1.0 - abs(f.y + 0.14) * 4.0), 3.0);
        vec2 w = fract(p * 160.0) - 0.5; vec3 cloth = c1 * (0.86 + 0.16 * step(0.0, w.x * w.y) + 0.06 * noise(p * 300.0));
        c = mix(mix(cloth, col, 0.35) * 0.9, col, thread);
        float border = sat(edge_at(uv, 3.0 * sc) - 0.45) * p_lines;
        c = mix(c, c2 * (0.7 + 0.5 * step(0.35, fract((p.x + p.y) * n * 0.9))), sat(border * 1.6));
    } else if (k == 6) {
        float n = 5.0 / S; vec2 g = p * n + vec2(fbm(p * 7.0), fbm(p * 7.0 + 31.0)) * 0.9 - 0.45, cell = floor(g);
        float best = 9.0, second = 9.0; vec2 id = vec2(0.0);
        for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) { vec2 o = cell + vec2(i, j); float d = length(g - o - hash22(o));
            if (d < best) { second = best; best = d; id = o; } else if (d < second) second = d; }
        vec2 h = hash22(id + 3.0);
        c = tex(uv + (h - 0.5) * 0.012) * (0.94 + 0.12 * h.x);
        float d = second - best, wide = (0.028 + 0.03 * noise(p * 20.0)) * p_lines;
        c *= 1.0 - 0.5 * sat(1.0 - (d - wide) / 0.06) * step(0.001, p_lines);
        float shine = 0.6 + 0.5 * noise(p * 60.0) + 0.9 * exp(-pow((fract((p.x + p.y) * 0.6 - t * 0.12) - 0.5) * 12.0, 2.0));
        c = mix(c, c1 * shine, sat((wide - d) / 0.012 + 0.5) * step(0.001, p_lines));
    } else if (k == 7) {
        vec3 s = vec3(0.0); float v = 0.0, gx = 0.0, gy = 0.0;
        vec2 o = vec2(10.0 * sc / u_res.x, 10.0 * sc / u_res.y);
        for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) v += lum_(tex(uv + vec2(i, j) * o));
        v /= 25.0; v += (fbm(p * 5.0 + t * 0.03) - 0.5) * 0.12;
        float n = 14.0 / S; float level = v * n;
        float w = max(fwidth(level), 0.02);
        float line = 1.0 - sat((abs(fract(level + 0.5) - 0.5) - w * 0.5) / w);
        float major = step(mod(floor(level + 0.5), 4.0), 0.5);
        if (major > 0.5) line = 1.0 - sat((abs(fract(level + 0.5) - 0.5) - w * 1.4) / w);
        vec3 land = v < 0.3 ? vec3(0.66, 0.8, 0.86) : mix(c2, vec3(0.72, 0.82, 0.58), sat((v - 0.3) * 2.0));
        land = mix(land, vec3(0.86, 0.72, 0.52), sat((v - 0.62) * 3.0));
        c = mix(land, base, 0.12) * (0.96 + 0.07 * noise(p * 400.0));
        c = mix(c, c1, line * (0.75 + 0.25 * major) * sat(p_lines));
        vec2 gr = abs(fract(p * 6.0) - 0.5) / 6.0; c = mix(c, c1, 0.18 * step(0.5 / 6.0 - 0.0012, max(gr.x, gr.y)));
    } else if (k == 8) {
        vec2 w = uv + vec2(noise(p * 90.0) - 0.5, noise(p * 90.0 + 4.0) - 0.5) * 0.008 * S;
        float v = lum_(soft(w, 5.0 * sc * S));
        float g = hash11(dot(floor(p * 420.0), vec2(17.3, 91.7)));
        vec3 wall = vec3(0.78, 0.76, 0.72) * (0.85 + 0.25 * fbm(p * 9.0));
        float row = floor(p.y * 14.0); vec2 br = vec2(fract(p.x * 7.0 + 0.5 * mod(row, 2.0)), fract(p.y * 14.0));
        wall *= 1.0 - 0.18 * step(min(br.x, br.y * 0.5), 0.025);
        c = wall;
        c = mix(c, c2, sat((0.62 - v) * 12.0 + (g - 0.5) * 2.2));
        c = mix(c, c1, sat((0.38 - v) * 14.0 + (g - 0.5) * 2.2));
        c = mix(c, c1, sat((edge_at(w, 2.0 * sc) - 0.55) * 3.0 + (g - 0.5)) * sat(p_lines));
        float col = floor(p.x * 45.0); float h = hash11(col);
        if (h > 0.86) { float y = uv.y - 0.006; float above = lum_(tex(vec2((col + 0.5) / 45.0 / A, y - 0.1 * hash11(col + 9.0))));
            float d = abs(fract(p.x * 45.0) - 0.5) / 45.0 - 0.0028; c = mix(c, above < 0.38 ? c1 : c2, sat(0.5 - d * u_res.y) * step(above, 0.55)); }
    } else if (k == 9) {
        float horizon = 0.62;
        float v = lum_(base);
        c = mix(vec3(0.12, 0.02, 0.28), c1, smoothstep(0.1, 0.6, v)); c = mix(c, c2, smoothstep(0.6, 0.98, v));
        c = mix(c, base, 0.15);
        vec2 s = p - vec2(A * 0.5, 0.36); float sun = length(s) - 0.2 * S;
        float cut = step(0.0, s.y) * step(fract(s.y * 28.0 - t * 0.6), sat(s.y * 4.0));
        float sky = smoothstep(0.55, 0.85, base.b) * smoothstep(horizon, horizon - 0.2, uv.y);
        c = mix(c, mix(vec3(1.0, 0.95, 0.35), c1, sat(s.y * 3.0 / S + 0.5)), sat(0.5 - sun * u_res.y) * (1.0 - cut) * sky);
        if (uv.y > horizon) { float z = 0.09 / (uv.y - horizon + 0.012); vec2 g = vec2((uv.x - 0.5) * A * z * 9.0, z * 4.0 + t);
            vec2 d = abs(fract(g) - 0.5); vec2 w = fwidth(g) * 1.2;
            float line = max(smoothstep(0.5 - w.x, 0.5, d.x), smoothstep(0.5 - w.y, 0.5, d.y));
            c = mix(c, c2, line * smoothstep(horizon, horizon + 0.1, uv.y) * sat(p_lines) * 0.85); }
        c += c2 * sat(edge_at(uv, 2.0 * sc) - 0.3) * 0.5 * p_lines;
        c *= 0.92 + 0.08 * sin(uv.y * u_res.y * PI * 0.7);
    } else if (k == 10) {
        float frame = floor(t * 3.0);
        vec2 w = uv + (vec2(noise(p * 30.0 + frame * 7.0), noise(p * 30.0 + 11.0 + frame * 5.0)) - 0.5) * 0.012;
        vec3 s = toned(soft(w, 8.0 * sc * S), 4.0, 1.5);
        float wax = noise(p * 330.0) * 0.6 + noise(p * 120.0) * 0.4;
        float dir = noise(vec2((p.x + p.y) * 170.0 / S, (p.x - p.y) * 14.0 / S + frame));
        float cover = sat((dir * 0.9 + wax * 0.8 - 0.55 + (1.0 - lum_(s)) * 0.5) * 2.4);
        vec3 paper = c2 * (0.93 + 0.1 * noise(p * 260.0));
        c = mix(paper, s, cover);
        float e = edge_at(w, 2.4 * sc);
        c = mix(c, c1, sat((e - 0.3) * 2.0) * sat(0.3 + wax) * p_lines);
    } else if (k == 11) {
        vec3 glow = vec3(0.0); float e0 = edge_at(uv, 2.0 * sc);
        for (int i = 0; i < 16; i++) { float a = float(i) * 2.39996, r = sqrt((float(i) + 0.5) / 16.0) * 0.022 * S;
            vec2 w = uv + vec2(cos(a) / A, sin(a)) * r; float e = sat(edge_at(w, 2.0 * sc) - 0.25);
            glow += mix(c1, c2, 0.5 + 0.5 * sin((w.x * A + w.y) * 5.0 + t)) * e * (1.0 - r / (0.025 * S)); }
        vec2 dir = vec2(0.02, -0.006) * S / vec2(A, 1.0); vec3 trail = vec3(0.0);
        for (int i = 1; i < 12; i++) { vec2 w = uv - dir * float(i) * 0.5 * (1.0 + 0.3 * sin(t * 2.0));
            vec3 s = tex(w); trail += pow(max(s - 0.6, 0.0), vec3(1.5)) * (1.0 - float(i) / 12.0); }
        vec3 core = mix(c1, c2, 0.5 + 0.5 * sin((p.x + p.y) * 5.0 + t));
        c = base * 0.16 + glow * 0.2 * p_lines + core * sat(e0 - 0.3) * p_lines + vec3(sat(e0 - 0.8)) * 0.8 * p_lines + trail * 0.5;
    } else {
        vec2 q = (p - vec2(A * 0.5, 0.5)); float r = length(q), a = atan(q.y, q.x) + t * 0.15;
        float R = 2.0 * atan(r / (0.36 * S)) / PI;
        float x = fract(a / TAU + 0.25);
        x = x < 0.5 ? x * 2.0 : 2.0 - x * 2.0;                        // mirrored, so there is no seam
        vec2 w = vec2(x, sat(1.0 - R * 1.08));
        c = tex(w);
        c = mix(c, tex(vec2(x, 0.02)), smoothstep(0.82, 0.93, R));
        c = mix(c, c1, smoothstep(0.9, 1.0, R));
        c += c2 * exp(-pow((R - 0.93) * 12.0, 2.0)) * 0.6 * p_lines;
        vec2 cell = floor(p * 70.0), f = fract(p * 70.0) - 0.5; c += step(0.965, hash11(dot(cell, vec2(17.3, 91.7)))) * exp(-dot(f, f) * 30.0) * smoothstep(0.92, 1.0, R);
    }
    return mix(base, sat(c), p_amount);
}
