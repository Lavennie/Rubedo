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
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)); float r = length(d * vec2(0.82, 1.0)), a = atan(d.y, d.x);
    float t = t_speed, tick = floor(t * 8.0), R = max(p_radius, 0.001);
    vec3 col = tex(uv), paint = p_color; float m = 0.0, out_ = smoothstep(R, R * (1.0 + p_soft * 1.5) + 0.01, r);
    if (p_mood == 0) {                                                   // jagged burst
        float n = 30.0, k = (a / TAU + 0.5) * n, i = floor(k), f = abs(fract(k) - 0.5) * 2.0;
        float spike = mix(1.25, 2.1, hash11(mod(i, n) + tick * 0.31));
        float border = R * (1.0 + (spike - 1.0) * (1.0 - pow(1.0 - f, 1.6)));
        m = sat((r - border) * u_res.y * 0.7);
        paint = mix(p_color, p_color2, sat((border + 0.012 - r) * 200.0) * m);
    } else if (p_mood == 1) {                                             // falling gloom lines
        float x = uv.x * aspect() * 70.0, i = floor(x), h = hash11(i);
        float len = 0.2 + 0.6 * h + 0.05 * sin(t * 2.0 + h * 20.0);
        float line = smoothstep(0.5, 0.15, abs(fract(x) - 0.5)) * smoothstep(len, len * 0.3, uv.y) * step(0.25, hash11(i + 3.0));
        col = mix(col, p_color * (0.5 + luma(col)), sat((1.0 - uv.y * 0.75) * p_amount * (0.35 + 0.65 * out_)));
        m = line * (0.4 + 0.6 * out_); paint = mix(p_color * 0.35, p_color2, step(0.75, h));
    } else if (p_mood == 2) {                                             // roaring flames
        float n = afbm(a, 7.0, r * 2.5 - t * 3.0), lick = r + (n - 0.5) * 0.55;
        m = smoothstep(R * 1.15, R * 1.55, lick);
        float band = smoothstep(R * 1.55, R * 2.4, lick + (afbm(a, 14.0, r * 4.0 - t * 4.0) - 0.5) * 0.3);
        paint = mix(p_color2, p_color, band); paint = mix(vec3(1.0, 0.95, 0.7), paint, smoothstep(R * 1.15, R * 1.45, lick));
    } else if (p_mood == 3) {                                             // bright sunburst
        float rays = step(0.5, fract(a / TAU * 22.0 + t * 0.08));
        paint = mix(p_color, p_color2, sat(rays * 0.85 + 1.2 - r * 1.8));
        m = out_;
        float star = gl(length(fract(uv * vec2(aspect(), 1.0) * 5.0 + hash21(floor(uv * vec2(aspect(), 1.0) * 5.0)) * 0.3) - 0.5), 0.06);
        paint = mix(paint, vec3(1.0), sat(star * 2.0) * step(0.7, hash21(floor(uv * vec2(aspect(), 1.0) * 5.0) + tick * 0.1)));
    } else if (p_mood == 4) {                                             // turning spiral
        float s = fract(a / TAU * 3.0 + log(r + 0.05) * 2.6 - t * 0.6);
        paint = mix(p_color, p_color2, smoothstep(0.45, 0.55, abs(s - 0.5) * 2.0));
        m = out_;
    } else if (p_mood == 6) {                                             // floating hearts
        paint = mix(p_color2, p_color, sat(r * 0.8)); m = out_;
        vec2 g = uv * vec2(aspect(), 1.0) * 6.0 + vec2(0.0, t * 0.5), id = floor(g); vec2 h = hash22(id);
        float heart = sd_heart((fract(g) - 0.5 - (h - 0.5) * 0.3) / (0.14 + 0.2 * h.x));
        paint = mix(paint, mix(vec3(1.0), p_color * 0.85, h.y), sat(-heart * 12.0));
    } else if (p_mood == 7) {                                             // blushing hatch strokes
        vec2 g = rot(0.5) * (uv * vec2(aspect(), 1.0)) * vec2(46.0, 7.0); float row = floor(g.y);
        g.x += hash11(row) * 5.0 + sin(t * 6.0 + row) * 0.15;
        float line = smoothstep(0.28, 0.08, abs(fract(g.x) - 0.5)) * smoothstep(0.5, 0.2, abs(fract(g.y) - 0.5)) * step(0.35, hash21(floor(g)));
        col = mix(col, p_color, out_ * p_amount * 0.55); m = line * out_; paint = p_color2;
    } else if (p_mood == 8) {                                             // rushing lines
        float y = uv.y * 90.0, i = floor(y), h = hash11(i);
        float x = fract(uv.x * (0.5 + h) - t * (0.6 + h) + h * 9.0);
        float line = smoothstep(0.5, 0.15, abs(fract(y) - 0.5)) * smoothstep(0.0, 0.5, x) * smoothstep(1.0, 0.85, x) * step(0.45, hash11(i + 7.0));
        float edge = sat(abs(uv.y - p_center_y) / R * 1.4 - 0.35);
        col = mix(col, p_color, edge * p_amount * 0.8); m = line * edge; paint = p_color2;
    } else if (p_mood == 9) {                                             // frozen with fear
        vec2 q = uv * vec2(aspect(), 1.0);
        vec3 v = voronoi(q * 9.0 + fbm(q * 7.0), 0.0);
        m = sat(out_ * (0.75 + 0.5 * fbm(q * 5.0))); paint = mix(p_color, p_color2, sat(smoothstep(0.1, 0.0, v.y - v.x) + pow(fbm(q * 25.0), 3.0) * 1.5));
        col = mix(col, vec3(luma(col)) * vec3(0.65, 0.8, 1.1), p_amount * 0.8);
    } else if (p_mood == 10) {                                            // light and glitter
        m = out_; paint = mix(p_color2, p_color, sat(r * 0.75 - 0.1));
        vec2 g = uv * vec2(aspect(), 1.0) * 8.0, id = floor(g); vec2 h = hash22(id), z = abs(fract(g) - 0.3 - 0.4 * h);
        float tw = pow(sat(sin(t * 3.0 + h.x * 30.0)), 2.0), glint = max(gl(z.x, 0.025) * gl(z.y, 0.2), gl(z.y, 0.025) * gl(z.x, 0.2));
        paint = mix(paint, vec3(1.0), sat(glint * tw * 2.0) * step(0.6, hash21(id + 4.0)));
    } else {                                                              // creeping dark haze
        float n = fbm3(vec3(uv * vec2(aspect(), 1.0) * 3.5 + vec2(0.0, t * 0.15), t * 0.3));
        m = sat((r - R + (n - 0.5) * 0.9) * 1.8);
        paint = mix(p_color, p_color2, smoothstep(0.5, 0.75, fbm3(vec3(d * 6.0 - vec2(0.0, -t * 0.4), t * 0.2))));
    }
    return mix(col, paint, sat(m * p_amount));
}
