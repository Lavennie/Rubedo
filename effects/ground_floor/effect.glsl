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
    vec3 col = tex(uv);
    float below = uv.y - p_horizon; if (below <= 0.0) return col;
    float z = 0.55 / (below + 0.012);
    vec2 g = vec2((uv.x - 0.5) * aspect() * z * 2.0, z * 1.4 + t_speed * 2.0) / p_size;
    float detail = sat(1.0 - z / p_size * 0.055);              // fade fine detail far away
    vec3 c; float t = u_time;
    if (p_ground == 0) { float n = fbm(g * 3.0), blades = noise(g * vec2(26.0, 9.0) + noise(g * 7.0) * 3.0);
        c = mix(p_color2, p_color, sat(n * 1.3 - 0.1 + (blades - 0.5) * detail * 1.2)); c += (step(0.93, hash21(floor(g * 9.0))) * gl(length(fract(g * 9.0) - 0.5), 0.2)) * detail * 0.5; }
    else if (p_ground == 1) { float dune = sin(g.x * 0.9 + fbm(g * 0.5) * 5.0 + g.y * 0.6), ripple = sin(g.y * 16.0 + fbm(g * 2.0) * 7.0);
        c = mix(p_color2, p_color, sat(0.65 + 0.5 * dune)) * (1.0 + ripple * 0.09 * detail + (noise(g * 40.0) - 0.5) * 0.16 * detail); }
    else if (p_ground == 2) { float n = fbm(g * 1.4), n2 = fbm(g * 1.4 + vec2(0.0, 0.18)); c = mix(p_color2, p_color, sat(0.75 + (n - n2) * 5.0 + (n - 0.5) * 0.5));
        c += step(0.985, hash21(floor(g * 24.0))) * (0.5 + 0.5 * sin(t * 4.0 + hash21(floor(g * 24.0) + 2.0) * 30.0)) * detail; }
    else if (p_ground == 3) { vec3 v = voronoi(g * 2.2 + fbm(g * 3.0) * 0.5, 0.0); float crack = smoothstep(0.1, 0.02, v.y - v.x) * (0.35 + 0.65 * detail);
        c = p_color * (0.75 + 0.4 * v.z) * (0.85 + 0.3 * fbm(g * 12.0)); c = mix(c, p_color2, crack); c *= 1.0 + 0.2 * smoothstep(0.1, 0.22, v.y - v.x) * detail - 0.1; }
    else if (p_ground == 4) { vec3 v = voronoi(g * 1.3 + vec2(fbm(g), fbm(g + 4.0)) * 1.2, t * 0.25);
        float crust = smoothstep(0.05, 0.28, v.y - v.x); float heat = fbm(g * 2.0 - vec2(t * 0.2, 0.0));
        vec3 hot = mix(p_color, vec3(1.0, 0.9, 0.35), sat(heat * 2.0 - 0.9) + (1.0 - crust) * 0.35);
        c = mix(hot, p_color2 * (0.7 + 0.8 * fbm(g * 9.0)), crust); c += p_color * (1.0 - crust) * 0.25; }
    else if (p_ground == 5) { vec3 v = voronoi(g * 3.0, 0.0); float gap = smoothstep(0.04, 0.14, v.y - v.x);
        c = p_color * (0.6 + 0.6 * v.z) * (1.15 - v.x * 0.6) * (0.85 + 0.3 * fbm(g * 14.0)); c = mix(p_color2, c, gap); }
    else if (p_ground == 6) { float x = g.x * 1.6, id = floor(x), y = g.y * 0.5 + hash11(id) * 7.0, bid = floor(y);
        float grain = noise(vec2(x * 26.0 + noise(vec2(y * 4.0, id)) * 3.0, y * 2.5 + bid * 9.0));
        c = mix(p_color2, p_color, sat(0.45 + grain * 0.6 + (hash21(vec2(id, bid)) - 0.5) * 0.6));
        float seam = min(abs(fract(x) - 0.5) - 0.48, abs(fract(y) - 0.5) - 0.492); c *= 1.0 - 0.6 * step(0.0, max(abs(fract(x) - 0.5) - 0.475, abs(fract(y) - 0.5) - 0.49)) * detail; }
    else if (p_ground == 7) { vec2 k = floor(g * 1.2); float chk = mod(k.x + k.y, 2.0); c = mix(p_color2, p_color, mix(0.5, chk, sat(detail * 1.6))) * (0.9 + 0.15 * fbm(g * 4.0)); }
    else if (p_ground == 8) { vec2 f = abs(fract(g * 1.1) - 0.5); float w = 0.012 * z / p_size + 0.012;
        float line = max(smoothstep(0.5 - w * 2.0, 0.5 - w * 0.5, f.x), smoothstep(0.5 - w * 2.0, 0.5 - w * 0.5, f.y));
        float glow_ = max(gl(0.5 - f.x, 0.09), gl(0.5 - f.y, 0.09));
        c = p_color2 + p_color * (line + glow_ * 0.55) * (0.5 + 0.5 * detail) + vec3(line * 0.3); }
    else if (p_ground == 10) { float n = fbm(g * 1.3), tuft = fbm(g * 17.0); c = mix(p_color2, p_color * (0.55 + tuft), smoothstep(0.38, 0.55, n)) * (0.85 + 0.3 * fbm(g * 5.0));
        vec2 k = floor(g * 5.0), h = hash22(k); float leaf = gl(length((fract(g * 5.0) - 0.3 - 0.4 * h) * vec2(1.0, 1.8)), 0.16) * step(0.86, hash21(k + 3.0)); c = mix(c, vec3(0.6, 0.35, 0.1), leaf * detail); }
    else if (p_ground == 11) { float n = fbm(g * 3.0), blades = noise(g * vec2(26.0, 9.0) + noise(g * 7.0) * 3.0); c = p_color * (0.55 + 0.5 * n + (blades - 0.5) * 0.6 * detail);
        vec2 k = floor(g * 6.0), h = hash22(k), q = (fract(g * 6.0) - 0.25 - 0.5 * h) * 4.5; float a = atan(q.y, q.x), bloom = sat((0.75 + 0.25 * cos(a * 5.0) - length(q)) * 3.0) * step(0.62, hash21(k + 9.0));
        vec3 petal = hash21(k) < 0.33 ? p_color2 : hash21(k) < 0.66 ? vec3(1.0, 0.92, 0.3) : vec3(0.97); petal = mix(petal, vec3(1.0, 0.75, 0.1), sat((0.25 - length(q)) * 8.0)); c = mix(c, petal, bloom * (0.4 + 0.6 * detail)); }
    else if (p_ground == 12) { vec2 k = floor(g * 0.9), f = abs(fract(g * 0.9) - 0.5); float vein = pow(1.0 - abs(sin(g.x * 2.4 + g.y + fbm(g * 1.7 + hash21(k) * 20.0) * 8.0)), 8.0);
        c = mix(p_color * (0.9 + 0.12 * hash21(k)), p_color2, vein * 0.75); c = mix(c, p_color2 * 0.6, step(0.485, max(f.x, f.y)) * detail); }
    else if (p_ground == 13) { vec3 v = voronoi(g * 0.9 + fbm(g * 1.5) * 0.6, 0.0); float crack = smoothstep(0.035, 0.0, v.y - v.x); c = mix(p_color2, p_color, sat(fbm(g * 0.8) * 1.5 - 0.35));
        c = mix(c, vec3(0.93, 0.98, 1.0), crack * 0.75 * detail + pow(fbm(g * vec2(9.0, 1.5)), 4.0) * 0.8); c += vec3(0.25) * gl(uv.x - 0.5 - sin(below * 30.0) * 0.02, 0.12) * gl(below - 0.12, 0.2); }
    else if (p_ground == 14) { vec2 q = g * 0.8 + vec2(t * 0.05, 0.0); float n = fbm(q + fbm(q * 2.3) * 0.7), lit = fbm(q + fbm(q * 2.3) * 0.7 + vec2(0.0, 0.14));
        c = mix(p_color2, p_color, sat(n * 1.7 - 0.35 + (n - lit) * 2.5)); }
    else if (p_ground == 15) { c = p_color2 + p_color * pow(fbm(g * 0.55 + vec2(t * 0.03, 0.0)), 3.0) * 1.3; vec2 k = floor(g * 9.0), h = hash22(k);
        c += gl(length(fract(g * 9.0) - 0.2 - 0.6 * h), 0.08) * step(0.82, hash21(k + 2.0)) * (0.5 + 0.5 * sin(t * 3.0 + h.x * 30.0)) * (0.4 + 0.6 * detail); }
    else { float n = fbm(vec2(g.x * 1.2, g.y * 3.0) + vec2(t * 0.25, t * 0.5)), n2 = noise(vec2(g.x * 4.0, g.y * 11.0) - t * 1.4);
        c = mix(p_color2, p_color, sat(n * 1.6 - 0.35 + below * 0.2)); c += vec3(0.85, 0.95, 1.0) * smoothstep(0.72, 0.95, n * 0.6 + n2 * 0.55) * detail; }
    vec3 sky = vec3(0.0); for (int i = 0; i < 5; i++) sky += src(vec2(0.1 + 0.2 * float(i), p_horizon * 0.55)); sky *= 0.2;
    c = mix(c, c * (0.45 + 1.1 * luma(col)), p_light);
    c = mix(c, mix(sky, p_color2, 0.15), p_fade * sat(1.0 - below / 0.28));
    float a = smoothstep(0.0, max(p_blend, 0.002), below) * p_opacity;
    return mix(col, c, a);
}
