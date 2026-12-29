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
    vec3 col = tex(uv); vec2 p = vec2(uv.x * aspect(), 1.0 - uv.y);
    if (p.y > p_height * 1.5 + 0.08) return col;
    float t = t_wind;
    for (int layer = 0; layer < 4; layer++) {
        float fl = float(layer), cell = 0.026 / p_density * (p_plant == 1 || p_plant == 5 ? 1.0 : 1.15);
        float shift = fl * 0.37 * cell, base = floor((p.x + shift) / cell);
        for (int i = -5; i <= 5; i++) {
            float id = base + float(i); vec2 h = hash22(vec2(id, fl * 7.0));
            float H = p_height * (0.45 + 0.75 * h.y) * (0.65 + fl * 0.14);
            if (p.y > H + 0.06) continue;
            float s = sat(p.y / H);
            float gust = sin(t * 1.7 + id * cell * 5.0) * 0.6 + sin(t * 3.1 + id * 1.7) * 0.25 + 0.3;
            float bx = (id + h.x) * cell - shift + ((h.x - 0.5) * 0.09 + gust * 0.05 * p_bend) * s * s;
            if (p_plant == 4) bx += sin(s * 9.0 - t * 3.0 + id) * 0.018 * p_bend * s;
            float w = cell * 0.2 * p_width * (p_plant == 4 ? 1.7 - s * 0.5 : p_plant == 1 || p_plant == 5 ? 0.45 : 1.0 - s * 0.92);
            float d = abs(p.x - bx) - w;
            float a = sat(0.5 - d * u_res.y) * step(p.y, H);
            vec3 c = mix(p_color, p_color2, p_plant == 0 || p_plant == 4 ? s * s : 0.0) * (0.65 + fl * 0.14);
            c *= 1.0 - p_shade * 0.6 * (1.0 - s);
            vec2 tip = p - vec2((id + h.x) * cell - shift + ((h.x - 0.5) * 0.09 + gust * 0.05 * p_bend), H);
            if (p_plant == 1) for (int k = 0; k < 6; k++) { float side = (k % 2) == 0 ? 1.0 : -1.0;
                vec2 e = rot(side * 0.55) * (tip - vec2(side * cell * 0.16 * p_width, -float(k / 2) * 0.012 - 0.006));
                float gd = (length(e / vec2(cell * 0.17 * p_width, 0.011)) - 1.0) * 0.004; float ga = sat(0.5 - gd * u_res.y);
                if (ga > a) { a = ga; c = p_color2 * (0.7 + fl * 0.11); } }
            if (p_plant == 2 && h.x > 0.55) { float gd = seg(tip, vec2(0.0, -0.01), vec2(0.0, -0.06)) - cell * 0.27 * p_width; float ga = sat(0.5 - gd * u_res.y);
                if (ga > a) { a = ga; c = p_color2 * (0.65 + fl * 0.14); } }
            if (p_plant == 3 && h.x > 0.6) { float sz = cell * 0.75 * p_width; vec2 e = rot(h.y * 6.0 + gust) * tip / sz;
                if (dot(e, e) < 2.0) { vec3 sp = sprite(6, e, 1.4 / (sz * u_res.y), h.y, u_time);
                    if (sp.x > a) { a = sp.x; vec3 pc = fract(h.y * 7.3) > 0.5 ? p_color2 : mix(p_color2, vec3(1.0, 0.95, 0.6), 0.8);
                        c = mix(pc, vec3(1.0, 0.75, 0.2), sp.y) * (0.75 + fl * 0.09); } } }
            if (p_plant == 5) for (int k = 0; k < 9; k++) { float side = (k % 3) - 1.0;
                vec2 e = tip - vec2(side * cell * 0.22 * p_width, -float(k) * 0.0085 + 0.004);
                float ga = sat(0.5 - (length(e) - cell * 0.21 * p_width * (0.55 + float(k) * 0.07)) * u_res.y);
                if (ga > a) { a = ga; c = p_color2 * (0.6 + fl * 0.13 + 0.12 * side); } }
            col = mix(col, c, a);
        }
    }
    return col;
}
