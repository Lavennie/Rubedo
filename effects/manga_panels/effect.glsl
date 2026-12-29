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
    vec2 p = uv * vec2(aspect(), 1.0); float W = aspect();
    float ids = 0.0, edge = 1e3; int n = 3;
    if (p_layout <= 1) { float sl = p_layout == 1 ? (p.y - 0.5) * 0.28 : 0.0; float x = (p.x + sl) / W * 3.0; ids = clamp(floor(x), 0.0, 2.0);
        edge = min(edge, min(abs(x - 1.0), abs(x - 2.0)) * W / 3.0); }
    else if (p_layout == 2) { float sx = p.x - W * 0.5 - (p.y - 0.5) * 0.1, sy = p.y - 0.5 + (p.x - W * 0.5) * 0.06; ids = step(0.0, sx) + 2.0 * step(0.0, sy); edge = min(abs(sx), abs(sy)); n = 4; }
    else if (p_layout == 3) { float sx = p.x - W * 0.58 - (p.y - 0.5) * 0.16, sy = p.y - 0.5 + (p.x - W * 0.8) * 0.18;
        ids = sx < 0.0 ? 0.0 : sy < 0.0 ? 1.0 : 2.0; edge = sx < 0.0 ? -sx : min(sx, abs(sy)); }
    else if (p_layout == 4) { float s = (p.x - W * 0.5) * 0.75 + (p.y - 0.5) * 0.66; ids = step(0.0, s); edge = abs(s); n = 2; }
    else if (p_layout == 6) { vec2 g = vec2(W / 4.0, 1.0 / 3.0); vec3 j = jigsaw(p / g, vec2(4.0, 3.0)); ids = j.x + j.y * 4.0; edge = j.z * min(g.x, g.y); n = 12; }
    else if (p_layout == 7) { vec2 g = p / vec2(W, 1.0) * 3.0, c = min(floor(g), vec2(2.0)); ids = c.x + c.y * 3.0; n = 9;
        vec2 f = abs(g - floor(g + 0.5)) * vec2(W, 1.0) / 3.0; edge = min(g.x > 0.5 && g.x < 2.5 ? f.x : 1e3, g.y > 0.5 && g.y < 2.5 ? f.y : 1e3); }
    else if (p_layout == 8) { float x = p.x / W * 4.0; ids = clamp(floor(x), 0.0, 3.0); n = 4;
        edge = min(min(abs(x - floor(x + 0.5)) * W / 4.0, abs(p.y - 0.5) * -1.0 + 0.36), 1e3);
        if (abs(p.y - 0.5) > 0.36) { float hole = max(abs(fract(p.x * 16.0) - 0.5) / 16.0 - 0.015, abs(abs(p.y - 0.5) - 0.43) - 0.025);
            return mix(vec3(0.05), p_color, sat(0.5 - hole * u_res.y)); } }
    else if (p_layout == 9) { vec2 h = vec2(0.42, 0.42 * 1.73205), a = mod(p, h) - h * 0.5, b = mod(p - h * 0.5, h) - h * 0.5;
        vec2 g = dot(a, a) < dot(b, b) ? a : b, c = p - g; ids = floor(hash21(floor(c * 17.0 + 0.5)) * 7.0); n = 7;
        edge = h.x * 0.5 - max(abs(g.x), abs(g.x) * 0.5 + abs(g.y) * 0.866); }
    else if (p_layout == 10) { float rr = length(p - vec2(W * 0.5, 0.5)) - 0.33; ids = rr < 0.0 ? 0.0 : p.x < W * 0.5 ? 1.0 : 2.0; n = 3;
        edge = rr < 0.0 ? -rr : min(rr, abs(p.x - W * 0.5)); }
    else { float m1 = 8.0, m2 = 8.0; vec2 a1 = vec2(0.0), a2 = vec2(0.0);
        for (int i = 0; i < 6; i++) { vec2 c = hash22(vec2(float(i), 4.0)) * vec2(W, 1.0); float d = length(p - c);
            if (d < m1) { m2 = m1; a2 = a1; m1 = d; a1 = c; ids = float(i); } else if (d < m2) { m2 = d; a2 = c; } }
        edge = dot(0.5 * (a1 + a2) - p, normalize(a2 - a1)); n = 6; }
    float frame = min(min(p.x, W - p.x), min(p.y, 1.0 - p.y)) - p_gutter * 0.5;
    float d = min(edge - p_gutter * 0.5, frame);
    float h = hash11(ids * 7.3 + 1.0), h2 = hash11(ids * 3.1 + 5.0);
    float born = p_reveal > 0.0 ? sat((u_time / p_reveal * float(n) - ids) * 1.6) : 1.0;
    born = 1.0 - pow(1.0 - born, 3.0);
    vec2 q = (uv - 0.5) / (1.0 + p_shift * (0.1 + h * 0.6)) + 0.5 + p_shift * 0.18 * (vec2(h2, h) - 0.5);
    q.x += (1.0 - born) * (mod(ids, 2.0) * 2.0 - 1.0) * 0.25;
    vec3 col = src(q);
    if (p_tint == 1 && mod(ids, 2.0) > 0.5) col = vec3(smoothstep(0.1, 0.9, luma(col)));
    if (p_tint == 2) col = mix(col, luma(col) * hsv2rgb(vec3(ids * 0.29 + 0.55, 0.55, 1.25)), 0.55);
    col = mix(p_color, col, born);
    col = mix(col, vec3(0.04), sat((0.004 * p_border - d) * u_res.y + 0.5) * step(0.001, p_border) * born);
    return mix(col, p_color, sat(0.5 - d * u_res.y));
}
