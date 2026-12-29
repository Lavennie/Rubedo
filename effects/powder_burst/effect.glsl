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
    vec3 col = tex(uv); float t = u_time - p_start; if (t < 0.0) return col;
    if (p_every > 0.0) t = mod(t, p_every);
    vec2 p = rel(uv, vec2(p_center_x, p_center_y));
    float grow = 1.0 - exp(-t * 3.2);
    for (int i = 0; i < p_clouds; i++) {
        float f = float(i); vec2 h = hash22(vec2(f, 4.0));
        float a = f / float(p_clouds) * TAU + h.x * 1.4 - 0.4;
        vec3 c = p_palette == 2 ? (i % 2 == 0 ? p_color : p_color2) : p_palette == 3 ? vec3(0.96, 0.94, 0.9) : hsv2rgb(vec3(fract(f * 0.618 + 0.92), p_palette == 1 ? 0.42 : 0.88, 1.0));
        vec2 dir = vec2(cos(a), sin(a) * 0.85), at = dir * p_radius * (0.25 + 0.45 * h.y) * grow;
        at.y += p_settle * 0.035 * t * t / (1.0 + t * 0.4);
        float s = p_radius * (0.14 + 0.34 * grow) * (0.8 + 0.4 * h.y) + t * 0.012;
        vec2 q = p - at;
        if (length(q) > s * 2.4) continue;
        vec2 w = q + (vec2(fbm(q * 9.0 + f * 7.0 - dir * t * 0.6), fbm(q * 9.0 + f * 13.0)) - 0.5) * s * 1.3;
        float stretch = dot(w, dir), across = dot(w, vec2(-dir.y, dir.x));
        float blob = exp(-(stretch * stretch / 1.7 + across * across) / (s * s) * 2.2);
        float n = fbm(w * 22.0 + f * 3.0 - dir * t);
        float m = sat((blob * (0.4 + 1.3 * n) - 0.12) * 1.6) * p_soft / (1.0 + max(t - 1.0, 0.0) * 0.45);
        col = mix(col, c * (0.82 + 0.35 * n), sat(m));
        vec2 g = (q - dir * s * 0.7 * grow) * 190.0; vec2 cell = floor(g);
        float dots = step(0.9, hash21(cell + f * 57.0)) * gl(length(fract(g) - 0.5), 0.34);
        col = mix(col, c, sat(dots * exp(-dot(q, q) / (s * s) * 0.9) * 2.0 * p_grain * sat(1.6 - t * 0.35) * sat(t * 9.0)));
    }
    return col;
}
