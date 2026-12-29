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
    vec2 A = vec2(p_x1 * aspect(), p_y1), B = vec2(p_x2 * aspect(), p_y2), p = uv * vec2(aspect(), 1.0);
    vec2 ax = B - A; float L = max(length(ax), 0.02); ax /= L; vec2 ay = vec2(-ax.y, ax.x);
    float S = L * 0.3 * p_size, k = p_appear > 0.0 ? sat(u_time / p_appear) : 1.0, t = u_time * p_speed;
    vec3 col = tex(uv);
    for (int e = 0; e < 2; e++) {
        vec2 c = e == 0 ? A : B; vec2 q = vec2(dot(p - c, ax), dot(p - c, ay)) / S; float side = e == 0 ? -1.0 : 1.0;
        if (p_style == 0) {
            vec2 z = q - vec2(side * 0.35, 0.95);
            float soft = gl(length(z * vec2(0.75, 1.5)), 0.75);
            col = mix(col, col * mix(vec3(1.0), p_color, 0.85), sat(soft * p_amount * k));
            float strokes = 0.0;
            for (int i = -2; i <= 2; i++) { vec2 m = vec2(float(i) * 0.3, 0.0); strokes += sat(1.0 - (seg(z, m + vec2(-0.09, 0.22), m + vec2(0.09, -0.22)) - 0.035) * S * u_res.y); }
            col = mix(col, p_color * 0.8, sat(strokes) * sat(p_amount) * k * 0.85);
        } else if (p_style == 1) {
            float y = q.y, x = q.x - side * 0.1 * max(y, 0.0) - 0.06 * sin(y * 3.0 - t * 9.0);
            float w = 0.34 + 0.1 * noise(vec2(y * 2.0 - t * 6.0, float(e))) + y * 0.03;
            float body = sat((w - abs(x)) * S * u_res.y) * smoothstep(0.1, 0.35, y) * step(y, k * 14.0);
            float flowing = noise(vec2(x * 7.0, y * 1.6 - t * 9.0));
            vec3 water = mix(vec3(0.45, 0.75, 1.0), vec3(1.0), smoothstep(0.45, 0.75, flowing) + smoothstep(w * 0.6, w, abs(x)));
            col = mix(col, mix(col, water, 0.8), body * sat(p_amount));
            col = mix(col, vec3(0.75, 0.9, 1.0), gl(length((q - vec2(0.0, 0.22)) * vec2(0.8, 2.0)), 0.3) * sat(p_amount) * k);
        } else if (p_style == 2) {
            for (int i = 0; i < 3; i++) {
                float f = fract(t * 0.45 + float(i) / 3.0 + float(e) * 0.17);
                vec2 z = (q - vec2(side * (0.25 + 0.5 * f), 0.2 + f * f * 3.5)) / (0.24 * (0.6 + 0.6 * f));
                float d = min(length(z - vec2(0.0, 0.3)) - 0.75, max(abs(z.x) * 1.25 - (z.y + 1.3) * 0.6, z.y - 0.3));
                float a = sat(0.5 - d * 0.24 * S * u_res.y) * (1.0 - smoothstep(0.8, 1.0, f)) * k;
                col = mix(col, mix(vec3(0.6, 0.85, 1.0), vec3(1.0), gl(length(z - vec2(-0.25, 0.1)), 0.28)), a * sat(p_amount) * 0.92);
            }
        } else if (p_style == 3) {
            float tw = 0.85 + 0.15 * sin(t * 7.0 + float(e) * 2.0);
            vec2 z = rot(sin(t * 2.0) * 0.2) * q / tw;
            float star = gl(z.x, 0.06) * gl(z.y, 0.65) + gl(z.y, 0.06) * gl(z.x, 0.65) + gl(length(z), 0.18);
            float dots = gl(length(q - vec2(0.3, -0.28)), 0.11) + gl(length(q - vec2(-0.28, 0.25)), 0.08);
            col = screen(col, sat(vec3(star + dots) + p_color * gl(length(q), 0.6) * 0.35) * sat(p_amount) * k);
        } else if (p_style == 4) {
            float flick = 0.85 + 0.15 * noise(vec2(t * 8.0, float(e)));
            vec2 trail = q - vec2(side * 0.9, -0.25) * sat(side * q.x / 1.6);
            float core = gl(length(q * vec2(0.8, 1.7)), 0.3), halo = gl(length(q * vec2(0.6, 1.2)), 1.0), tail = gl(trail.y, 0.12) * smoothstep(2.6, 0.2, side * q.x) * step(0.0, side * q.x);
            col = screen(col, sat((p_color * (halo * 0.8 + tail) + vec3(1.0) * core) * flick * p_amount * k));
        } else if (e == 0) {
            vec2 m = (A + B) * 0.5; vec2 z = vec2(dot(p - m, ax), dot(p - m, ay));
            float shade = smoothstep(L * 1.25, L * 0.45, abs(z.x)) * smoothstep(S * 1.1, -S * 0.3, z.y) * smoothstep(-S * 5.0, -S * 1.5, z.y);
            float lines = 0.75 + 0.25 * smoothstep(0.3, 0.7, abs(fract(z.x / S * 3.0) - 0.5) * 2.0);
            col = mix(col, p_color * 0.12 * lines, sat(shade * p_amount * k * (1.1 - lines * 0.15)));
        }
    }
    return col;
}
