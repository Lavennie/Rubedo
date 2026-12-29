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
    vec2 p = uv * vec2(aspect(), 1.0), c0 = vec2(p_center_x * aspect(), p_center_y);
    vec2 shift = vec2(0.0); float white = 0.0, dark = 0.0, hole = 0.0, flash = 0.0, shake = 0.0;
    for (int i = 0; i < p_count; i++) {
        float f = float(i) + float(p_seed) * 17.0, t = u_time - p_first - float(i) * p_interval;
        if (t < 0.0) continue;
        vec2 h = hash22(vec2(f, 2.0));
        vec2 c = c0 + (p_count == 1 ? vec2(0.0) : vec2(cos(h.x * TAU), sin(h.x * TAU)) * sqrt(h.y) * p_radius * 1.6);
        vec2 d = p - c; float r = length(d), a = atan(d.y, d.x), S = 0.022 * p_size;
        flash += gl(r, S * 5.0) * exp(-t * 25.0); shake += exp(-t * 14.0) * sin(t * 80.0);
        float jag = (anoise(a, 6.0, f) - 0.5) * S * 0.5;
        hole = max(hole, ink(r + jag - S * 0.55));
        float crush = smoothstep(S * 2.2, S * 0.6, r + jag * 2.0);
        white = max(white, crush * (0.35 + 0.55 * noise(vec2(a * 14.0, r * 260.0))));
        float n = 9.0 + floor(hash11(f) * 5.0), k = a / TAU * n + (noise(vec2(r * 30.0, f)) - 0.5) * 0.45 + (noise(vec2(r * 90.0, f + 3.0)) - 0.5) * 0.15;
        float id = mod(floor(k + 0.5), n), len = S * (3.0 + 11.0 * pow(hash11(id + f), 2.0)) * p_cracks;
        float radial = abs(fract(k + 0.5) - 0.5) * r * TAU / n;
        float line = sat((0.0014 - radial) * u_res.y + 0.3) * smoothstep(len, len * 0.5, r);
        float shift_ring = hash11(floor(k) + f * 3.0);
        for (int j = 1; j <= 3; j++) {
            float R = S * (1.6 + float(j) * 1.7 + shift_ring * 1.2);
            float on = step(0.45, hash11(floor(k) * 7.0 + float(j) + f)) * step(R, len + S * 2.0);
            line = max(line, sat((0.0011 - abs(r - R)) * u_res.y + 0.2) * on * 0.75);
        }
        white = max(white, line * step(S * 0.6, r));
        dark = max(dark, sat((0.002 - abs(radial - 0.0022)) * u_res.y) * smoothstep(len, len * 0.4, r) * 0.6);
        float zone = smoothstep(len, len * 0.3, r);
        shift += (hash22(vec2(floor(k), f)) - 0.5) * 0.02 * zone * p_refract * step(S, r);
    }
    vec3 col = src(uv + shift + vec2(shake * 0.004));
    col = mix(col, col * 0.35, dark);
    col = mix(col, vec3(0.93, 0.96, 1.0), white * 0.85);
    col = mix(col, vec3(0.015), hole);
    return col + vec3(1.0, 0.85, 0.55) * flash;
}
