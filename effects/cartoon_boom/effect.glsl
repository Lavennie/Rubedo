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

float cloud(vec2 q, float R, float seed, float t, int n) {
    float d = length(q) - R * 0.72;
    for (int i = 0; i < n; i++) { float f = float(i), a = f / float(n) * TAU + seed + t * 0.25;
        float h = hash11(f + seed * 17.0);
        d = min(d, length(q - vec2(cos(a), sin(a)) * R * (0.68 + 0.14 * h)) - R * (0.24 + 0.16 * hash11(f * 3.0 + seed))); }
    return d;
}
vec3 effect(vec2 uv) {
    float k = moment(p_duration, p_every); vec3 col = tex(uv);
    if (k >= 1.0) return col;
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)); float a = atan(d.y, d.x), r = length(d);
    float grow = 1.0 - pow(1.0 - sat(k * 2.6), 3.0); grow += 0.12 * sin(sat(k * 3.0) * PI);
    float fade = 1.0 - smoothstep(0.62, 1.0, k), R = p_radius * grow, lw = 0.006 * p_outline;
    if (p_style == 3) { d.y *= 2.3; }
    float n = 18.0, i = mod(floor((a / TAU + 0.5) * n), n), off = (fract((a / TAU + 0.5) * n) - 0.5) * TAU / n * r;
    float h = hash11(i + 2.0), head = p_radius * (0.6 + 1.6 * (1.0 - pow(1.0 - k, 3.0))) * (0.7 + 0.6 * h);
    float line = max(abs(off) - 0.0065 * (1.0 - k), max(head - p_radius * 0.45 * (1.0 - k) - r, r - head));
    col = mix(col, vec3(0.1), ink(line - lw * 0.6) * step(h, p_lines * 0.6));
    col = mix(col, mix(vec3(1.0), p_color2, 0.35), ink(line) * step(h, p_lines * 0.6));
    if (p_style == 2) {
        float m = 13.0, s = (a / TAU + 0.5) * m, id = floor(s), tri = abs(fract(s) - 0.5) * 2.0;
        for (int layer = 0; layer < 3; layer++) {
            float fl = float(layer), scale = 1.0 - fl * 0.24;
            float border = R * scale * mix(1.25 + 0.4 * hash11(mod(id, m) + fl * 7.0), 0.78, 1.0 - tri);
            float sd = r - border;
            col = mix(col, vec3(0.08), ink(sd - lw * 1.8) * fade * step(0.001, p_outline));
            col = mix(col, layer == 0 ? p_color : layer == 1 ? p_color2 : vec3(1.0), ink(sd) * fade);
        }
        return col;
    }
    float t = u_time;
    int layers = p_style == 0 ? 3 : 1;
    for (int layer = 0; layer < layers; layer++) {
        float fl = float(layer), scale = 1.0 - fl * 0.27;
        vec2 q = d; q.y += fl * R * 0.04;
        if (p_style == 1) q.y += k * p_radius * 0.25;
        float sd = cloud(q, R * scale * (p_style == 1 ? 1.0 + k * 0.35 : 1.0), fl * 2.1 + 0.4, t * (fl * 0.5 - 0.4), 11 - layer * 2);
        float gap = smoothstep(0.4, 1.0, k) * R * 1.25;
        float holes = (p_style != 0 || k > 0.45) && gap > 0.001 ? -cloud(q + vec2(0.0, R * 0.08), gap, 5.3, t, 7) : -1.0;
        sd = max(sd, holes);
        vec3 c = p_style == 0 ? (layer == 0 ? p_color : layer == 1 ? p_color2 : vec3(1.0, 0.99, 0.9)) : mix(vec3(0.96, 0.95, 0.93), p_color2, p_style == 3 ? 0.35 : 0.0);
        c *= 1.0 - 0.18 * sat((q.y / max(R, 1e-3) - 0.05) * 1.6);
        col = mix(col, vec3(0.1), ink(sd - lw) * fade * step(0.001, p_outline));
        col = mix(col, c, ink(sd) * fade);
    }
    return col + exp(-k * 16.0) * 0.5 * step(float(p_style), 0.5);
}
