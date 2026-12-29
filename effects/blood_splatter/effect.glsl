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

float field(vec2 p, float t) {
    float total = -1.0;
    for (int s = 0; s < p_splats; s++) {
        float fs = float(s) + float(p_seed) * 7.0;
        vec2 c = vec2(p_center_x * aspect(), p_center_y) + (s == 0 ? vec2(0.0) : (hash22(vec2(fs, 2.0)) - 0.5) * vec2(1.4, 0.8));
        float R = p_radius * (s == 0 ? 1.0 : 0.35 + 0.5 * hash11(fs)), age = t - float(s) * 0.12;
        if (age < 0.0) continue;
        float grow = sat(age / 0.09); vec2 d = p - c; float r = length(d), a = atan(d.y, d.x);
        if (r > R * 3.5 && abs(d.x) > R) continue;
        float n = afbm(a, 3.0, fs), spikes = pow(anoise(a, 11.0, fs + 4.0), 5.0);
        float body = R * grow * (0.38 + 0.3 * n + 1.3 * spikes) - r;
        total = max(total, body / R);
        for (int i = 0; i < 34; i++) {
            if (float(i) >= p_drops * 34.0) break;
            float f = float(i) + fs * 61.0; vec2 h = hash22(vec2(f, 9.0));
            float ang = h.x * TAU, dist = R * (0.75 + 1.9 * h.y * h.y) * grow, sz = R * (0.018 + 0.09 * pow(hash11(f), 3.0));
            vec2 dir = vec2(cos(ang), sin(ang)), e = d - dir * dist;
            float along = dot(e, dir), across = dot(e, vec2(-dir.y, dir.x));
            total = max(total, (sz - length(vec2(along / (1.0 + 2.2 * h.y), across))) / R);
        }
        for (int i = 0; i < 6; i++) {
            float f = float(i) + fs * 13.0; if (hash11(f + 0.5) > p_drips) continue;
            float x = (hash11(f + 1.5) - 0.5) * R * 1.1, len = R * (0.6 + 2.4 * hash11(f + 2.5)) * (1.0 - exp(-age * (0.3 + 0.5 * hash11(f))));
            float w = R * (0.025 + 0.035 * hash11(f + 3.5));
            float y = d.y, on = seg(d, vec2(x, 0.0), vec2(x + sin(y * 40.0) * w * 0.3, len));
            total = max(total, (w * (0.7 + 0.3 * sat(y / max(len, 0.001))) - on) / R);
            total = max(total, (w * 1.5 - length((d - vec2(x, len)) * vec2(1.0, 0.8))) / R);
        }
    }
    return total * p_radius;
}
vec3 effect(vec2 uv) {
    float t = u_time - p_hit; vec3 col = tex(uv);
    if (t < 0.0) return col;
    vec2 p = uv * vec2(aspect(), 1.0); float d = field(p, t);
    if (d < -0.01) return col;
    float e = 0.004, dx = field(p + vec2(e, 0.0), t) - d, dy = field(p + vec2(0.0, e), t) - d;
    float depth = sat(d / 0.012);
    vec3 nrm = normalize(vec3(-vec2(dx, dy) * 1.6 * (1.0 - depth), e));
    float spec = pow(sat(dot(nrm, normalize(vec3(-0.5, -0.6, 0.62)))), 24.0);
    vec3 blood = p_color * (0.72 + 0.45 * fbm(p * 11.0) - 0.15 * depth);
    blood = mix(blood, col * p_color * 1.6, 0.18 * (1.0 - depth));
    blood += spec * p_wet * 0.75;
    return mix(col * (1.0 - 0.25 * sat(1.0 + d / 0.01) * step(d, 0.0)), blood, ink(-d));
}
