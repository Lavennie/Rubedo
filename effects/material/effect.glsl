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

float height_(vec2 q) {
    if (p_surface == 0) { vec2 g = q * vec2(9.0, 19.0); g.x += 0.5 * mod(floor(g.y), 2.0); vec2 f = abs(fract(g) - 0.5);
        float brick = smoothstep(0.5, 0.42, f.x) * smoothstep(0.5, 0.36, f.y); return brick * (0.75 + 0.25 * hash21(floor(g))) + (fbm(q * 90.0) - 0.5) * 0.25; }
    if (p_surface == 1) { float x = q.x * 7.0, id = floor(x); float grain = noise(vec2(x * 22.0 + noise(vec2(q.y * 7.0, id)) * 5.0, q.y * 6.0 + id * 9.0));
        return smoothstep(0.5, 0.455, abs(fract(x) - 0.5)) * (0.65 + grain * 0.35); }
    if (p_surface == 2) return fbm(q * 7.0) * 0.9 + abs(fbm(q * 19.0) - 0.5) * 0.8;
    if (p_surface == 3) { vec2 g = q * 120.0; float chk = mod(floor(g.x) + floor(g.y), 2.0); vec2 f = fract(g);
        return mix(sin(f.x * PI), sin(f.y * PI), chk) * 0.5 + noise(q * 60.0) * 0.25; }
    if (p_surface == 4) { vec3 v = voronoi(q * 11.0 + fbm(q * 9.0) * 1.4, 0.0); return 0.7 * smoothstep(0.0, 0.07, v.y - v.x) + fbm(q * 40.0) * 0.3; }
    if (p_surface == 5) return fbm(q * 16.0) * 0.45 + smoothstep(0.55, 0.7, fbm(q * 4.0 + 3.0)) * fbm(q * 60.0) * 0.7;
    if (p_surface == 6) { vec3 v = voronoi(q * 55.0, 0.0); return smoothstep(0.0, 0.35, v.y - v.x) * 0.55 + fbm(q * 6.0) * 0.35; }
    if (p_surface == 8) return 0.6 + 0.12 * fbm(q * 9.0);
    if (p_surface == 9) { float twill = sin((q.x * 2.0 + q.y) * 260.0); return 0.5 + 0.22 * twill + (noise(q * vec2(160.0, 30.0)) - 0.5) * 0.5; }
    if (p_surface == 10) { vec2 f = abs(fract(q * 5.0) - 0.5); return smoothstep(0.5, 0.465, max(f.x, f.y)) * (0.92 + 0.08 * fbm(q * 40.0)); }
    if (p_surface == 11) { vec2 g = q * 34.0; float chk = mod(floor(g.x) + floor(g.y), 2.0); vec2 f = fract(g); return 0.25 + 0.65 * sin((chk < 0.5 ? f.x : f.y) * PI); }
    if (p_surface == 12) { vec2 g = q * vec2(13.0, 17.0); float row = floor(g.y); float best = 0.0;
        for (int k = 1; k >= -1; k--) { float rr = row + float(k); vec2 c = vec2(floor(g.x - 0.5 * mod(rr, 2.0)) + 0.5 + 0.5 * mod(rr, 2.0), rr + 0.3);
            float d = length((g - c) * vec2(1.6, 0.85)); if (d < 1.0) best = 0.25 + 0.75 * sqrt(1.0 - d * d * 0.8); }
        return best; }
    if (p_surface == 13) { vec3 v = voronoi(q * 60.0, 0.0); return 0.3 + 0.5 * v.z + 0.2 * fbm(q * 120.0); }
    return 0.5 + 0.5 * sin(q.x * 180.0) * 0.55 + (fbm(q * 80.0) - 0.5) * 0.35;
}
vec3 effect(vec2 uv) {
    vec3 col = tex(uv); vec2 q = uv * vec2(aspect(), 1.0) / p_size;
    float e = 1.5 / (u_res.y * p_size), h = height_(q), hx = height_(q + vec2(e, 0.0)) - h, hy = height_(q + vec2(0.0, e)) - h;
    float a = radians(p_light_angle); float lit = -(hx * cos(a) + hy * sin(a)) * -1.0;
    lit = (hx * -cos(a) + hy * -sin(a)) * 1.6 * p_relief;
    vec3 base = p_surface == 0 ? vec3(0.62, 0.3, 0.22) : p_surface == 1 ? vec3(0.58, 0.39, 0.22) : p_surface == 2 ? vec3(0.55, 0.54, 0.52)
              : p_surface == 3 ? vec3(0.9, 0.87, 0.78) : p_surface == 4 ? vec3(0.83, 0.76, 0.62) : p_surface == 5 ? vec3(0.42, 0.44, 0.47) : p_surface == 6 ? vec3(0.45, 0.27, 0.16) : vec3(0.7, 0.55, 0.36);
    if (p_surface == 8) base = mix(vec3(0.93, 0.92, 0.9), vec3(0.36, 0.38, 0.44), pow(1.0 - abs(sin(q.x * 5.0 + fbm(q * 4.0) * 9.0)), 7.0) + 0.25 * pow(fbm(q * 9.0 + 4.0), 3.0));
    if (p_surface == 9) base = vec3(0.2, 0.34, 0.56) + 0.14 * step(0.62, noise(q * vec2(200.0, 40.0)));
    if (p_surface == 10) base = vec3(0.84, 0.8, 0.72) * (0.85 + 0.25 * hash21(floor(q * 5.0))) * mix(0.55, 1.0, smoothstep(0.05, 0.4, h));
    if (p_surface == 11) base = vec3(0.17, 0.18, 0.2);
    if (p_surface == 12) base = mix(vec3(0.08, 0.22, 0.12), vec3(0.35, 0.62, 0.28), h);
    if (p_surface == 13) base = mix(vec3(0.5, 0.34, 0.18), vec3(0.82, 0.64, 0.4), h);
    base *= 0.72 + 0.42 * h;
    if (p_surface == 0) { float mortar = smoothstep(0.35, 0.05, h); base = mix(base * (0.8 + 0.4 * hash21(floor(q * vec2(9.0, 19.0) + vec2(0.5 * mod(floor(q.y * 19.0), 2.0), 0.0)))), vec3(0.72, 0.7, 0.66), mortar); }
    if (p_surface == 5) base = mix(base, vec3(0.56, 0.26, 0.09) * (0.7 + 0.8 * fbm(q * 50.0)), smoothstep(0.52, 0.68, fbm(q * 4.0 + 3.0)));
    float wear = smoothstep(0.25, 0.75, fbm(q * 6.0 + 11.0));
    float cover = sat(p_paint * 1.6 - wear * (1.0 - p_paint) * 1.6 - (1.0 - p_paint) * 0.3);
    if (p_surface == 0) cover *= 0.45 + 0.55 * smoothstep(0.1, 0.4, h);
    vec3 painted = overlay(base, col) * 0.35 + col * (0.45 + 0.55 * base / max(luma(base), 0.2)) * 0.65;
    vec3 outc = mix(base, painted, cover);
    outc *= 1.0 + lit;
    return mix(col, outc, p_amount);
}
