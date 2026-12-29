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
    float cell = u_res.x / float(p_across); vec2 px = uv * u_res, id = floor(px / cell), f = fract(px / cell) - 0.5;
    vec2 centre = (id + 0.5) * cell / u_res;
    vec3 c = vec3(0.0);
    for (int i = 0; i < 4; i++) c += tex(centre + (vec2(i % 2, i / 2) - 0.5) * cell * 0.4 / u_res);
    c *= 0.25;
    float n = float(p_colors - 1); c = floor(c * n + 0.5) / n;
    float aa = 1.0 / cell, r = length(f);
    if (p_build > 0.0) {
        float rows = u_res.y / cell, when = (rows - id.y + hash21(id) * 3.0) / (rows + 4.0);
        if (u_time / p_build < when) return p_color * (0.9 + 0.1 * step(0.46, max(abs(f.x), abs(f.y))));
    }
    vec3 o;
    if (p_shape == 0) {
        o = c * (1.0 - 0.3 * step(0.47, max(abs(f.x), abs(f.y))));
        o += (f.x + f.y < 0.0 ? 0.07 : -0.05) * step(0.42, max(abs(f.x), abs(f.y)));
        o *= 1.0 - 0.3 * p_studs * sat(1.0 - abs(length(f - vec2(0.07, 0.09)) - 0.29) / 0.09) * step(0.29, r);
        float top = sat((0.29 - r) / aa + 0.5);
        o = mix(o, c * (1.0 + 0.16 * p_studs * (-(f.x + f.y) * 1.8)), top);
        o += p_shine * gl(length(f - vec2(-0.1, -0.12)), 0.09) * 0.55 * top;
    } else if (p_shape == 1) {
        float ring = sat((0.47 - r) / aa + 0.5) * sat((r - 0.17) / aa + 0.5);
        o = mix(p_color, c * (1.08 - (f.x + f.y) * 0.45), ring) + p_shine * gl(length(f - vec2(-0.2, -0.22)), 0.08) * ring * 0.6;
    } else if (p_shape == 2) {
        o = p_color * (0.9 + 0.1 * step(0.4, max(abs(f.x), abs(f.y))));
        for (int i = 0; i < 2; i++) {
            vec2 q = rot(i == 0 ? 0.7854 : -0.7854) * f;
            float d = length(vec2(max(abs(q.x) - 0.45, 0.0), q.y)) - 0.15;
            float a = sat(0.5 - d / aa);
            o = mix(o, c * (1.0 - 0.25 * abs(q.y) / 0.15 + 0.12 * sin(q.x * 40.0 + q.y * 70.0) + float(i) * 0.08), a);
        }
    } else if (p_shape == 3) {
        float a = sat((0.5 - r) / aa + 0.5);
        float ang = atan(f.y, f.x), flash = pow(sat(sin(ang * 2.0 + hash21(id) * TAU + u_time * 2.0) * 0.5 + 0.5), 6.0);
        o = mix(p_color * 0.3, c * (0.75 + flash * 0.8 * p_shine) + flash * p_shine * 0.25, a) * (1.0 - 0.4 * step(r, 0.07));
    } else {
        vec2 q = rot((hash21(id) - 0.5) * 0.12) * f;
        float d = max(abs(q.x), abs(q.y)) - 0.45;
        o = p_color * (1.0 - 0.35 * sat(1.0 - (max(abs(f.x - 0.05), abs(f.y - 0.07)) - 0.43) / 0.06));
        o = mix(o, c * (0.96 + 0.1 * (q.y + 0.5)) + 0.03, sat(0.5 - d / aa));
    }
    return o;
}
