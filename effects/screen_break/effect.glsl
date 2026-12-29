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

vec3 effect(vec2 uv) {
    vec2 p = uv * vec2(aspect(), 1.0), c = vec2(p_center_x * aspect(), p_center_y);
    float k = sat((u_time - p_start) / p_duration);
    if (p_motion == 2) k = 1.0 - k;
    float cell = aspect() / float(p_pieces);
    if (k <= 0.0) return tex(uv);
    vec3 col = p_back; bool found = false; float order_best = -1.0;
    // walk the pieces that could now cover this pixel
    vec2 guess = p;
    float t = k * p_duration;
    vec2 away = p - c;
    int ny = int(ceil(1.0 / cell)) + 1, nx = p_pieces + 1;
    for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) {
        vec2 id = vec2(i, j); vec2 h = hash22(id + 3.0);
        vec2 home = (id + (p_shape == 0 ? 0.15 + 0.7 * hash22(id) : vec2(0.5))) * cell;
        vec2 from = home - c; float dist = length(from); vec2 out_ = from / max(dist, 1e-3);
        float delay = (p_motion == 0 ? h.x * 0.45 : dist * 0.35 + h.x * 0.1), a = sat((k - delay * 0.7) / 0.55);
        vec2 pos = home; float ang = 0.0, scale = 1.0;
        if (p_motion == 0) { pos += vec2((h.y - 0.5) * 0.25 * a, a * a * 1.6); ang = (h.x - 0.5) * 5.0 * a; }
        else if (p_motion == 1 || p_motion == 2) { pos += out_ * a * a * (0.9 + h.y) + vec2(0.0, a * a * a * 0.3); ang = (h.y - 0.5) * 7.0 * a; scale = 1.0 + a * (h.x - 0.2); }
        else if (p_motion == 3) { float s = hash11(float(j) * 7.0) > 0.5 ? 1.0 : -1.0; pos.x += s * smoothstep(0.0, 1.0, a) * aspect() * 1.3; }
        else { pos = mix(home, c, a * a); ang = a * a * 5.0; scale = 1.0 - a * a; }
        vec2 d = p - pos; float reach = cell * 1.4 * max(scale, 0.01);
        if (dot(d, d) > reach * reach) continue;
        float flip = 1.0 - 0.7 * abs(sin(a * p_spin * (2.0 + h.x * 4.0))) * step(0.001, p_spin) * (p_motion == 3 ? 0.0 : 1.0);
        vec2 q = rot(-ang * p_spin) * d / max(scale, 0.01); q.x /= max(flip, 0.25);
        vec2 orig_p = home + q;
        if (orig_p.x < 0.0 || orig_p.y < 0.0 || orig_p.x > aspect() || orig_p.y > 1.0) continue;
        // which piece does that spot belong to?
        vec2 win = vec2(-9.0); float edge = 1.0;
        if (p_shape == 0) {
            vec2 base = floor(orig_p / cell); float m1 = 9.0, m2 = 9.0; vec2 c1 = vec2(0.0), c2 = vec2(0.0);
            for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
                vec2 g = base + vec2(x, y); vec2 s = (g + 0.15 + 0.7 * hash22(g)) * cell; float dd = length(orig_p - s);
                if (dd < m1) { m2 = m1; c2 = c1; m1 = dd; c1 = s; win = g; } else if (dd < m2) { m2 = dd; c2 = s; }
            }
            if (win == id) edge = dot(0.5 * (c1 + c2) - orig_p, normalize(c2 - c1));
        } else if (p_shape == 1) {
            vec3 j = jigsaw(orig_p / cell, vec2(float(p_pieces), ceil(1.0 / cell))); win = j.xy; edge = j.z * cell;
        } else {
            vec2 f = fract(orig_p / cell); win = floor(orig_p / cell); vec2 e = min(f, 1.0 - f); edge = min(e.x, e.y) * cell;
            if (p_shape == 3) { bool upper = f.x > f.y; win.x = win.x * 2.0 + (upper ? 1.0 : 0.0); edge = min(edge, abs(f.x - f.y) * 0.707 * cell);
                if (win.x != id.x * 2.0 && win.x != id.x * 2.0 + 1.0) continue; win.x = id.x; }
        }
        if (win != id) continue;
        float order = hash21(id) + a * 2.0;
        if (order <= order_best) continue;
        order_best = order; found = true;
        vec3 pc = tex(orig_p / vec2(aspect(), 1.0));
        pc *= 1.0 + (h.y - 0.5) * 0.5 * sat(a * 4.0) * p_glass;
        pc += p_glass * sat(1.0 - edge / 0.004) * 0.7 * sat(k * 12.0);
        pc += p_glass * pow(sat(sin((q.x + q.y) * 30.0 + h.x * 20.0 + a * 12.0)), 8.0) * 0.25 * sat(a * 3.0);
        col = pc;
    }
    return col;
}
