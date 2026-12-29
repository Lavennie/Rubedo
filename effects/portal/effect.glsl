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
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c) / p_radius; d.x /= max(0.1, 1.0 - p_squash);
    float open = p_grow > 0.0 ? sat(u_time / p_grow) : 1.0; open = 1.0 - pow(1.0 - open, 3.0);
    float r = length(d) / max(open, 0.001), a = atan(d.y, d.x), t = t_spin * TAU;
    float n = afbm(a - t + r * 2.5, 3.0, r * 3.0 - u_time), n2 = afbm(a - t * 1.6 + r * 5.0, 9.0, r * 6.0);
    vec3 col = tex(uv);
    float rim = r - 1.0 + (n - 0.5) * 0.25 * p_edge;
    if (rim < 0.0) {
        vec3 world;
        if (p_inside == 0) world = src(c + (rot(0.5 * (1.0 - r) * sin(t * 0.3)) * d) * p_radius * -1.2 + 0.015 * vec2(sin(d.y * 9.0 + u_time * 2.0), cos(d.x * 7.0 - u_time))).gbr * vec3(0.85, 1.0, 1.2);
        else if (p_inside == 1) world = p_color * 0.25 * afbm(a + 3.0 / (r + 0.3) - t, 4.0, 2.0 / (r + 0.2) + u_time) * r;
        else if (p_inside == 2) world = src(c + rot(sin(t * 0.5) * 3.0 * (1.0 - r) * (1.0 - r)) * (uv - c));
        else if (p_inside == 4) { float f = fbm(vec2(d.x * 3.0, d.y * 3.0 + u_time * 1.6) + fbm(d * 4.0 - vec2(0.0, u_time))); world = mix(vec3(0.12, 0.0, 0.0), vec3(1.0, 0.35, 0.02), smoothstep(0.35, 0.7, f)) + vec3(1.0, 0.85, 0.3) * pow(sat(f * 1.6 - 0.7), 3.0); }
        else if (p_inside == 5) { float caustic = pow(1.0 - abs(noise3(vec3(d * 5.0, u_time * 0.6)) * 2.0 - 1.0), 6.0); world = mix(vec3(0.0, 0.03, 0.12), vec3(0.02, 0.45, 0.6), sat(0.6 - d.y * 0.6)) + caustic * 0.3;
            vec2 g = d * 7.0 + vec2(0.0, u_time * 1.4); world += gl(length(fract(g) - 0.3 - 0.4 * hash22(floor(g))) - 0.1, 0.025) * step(0.8, hash21(floor(g))) * 0.7; }
        else if (p_inside == 6) { vec2 g = d * vec2(16.0, 12.0); float x = floor(g.x), fall = fract(hash11(x) * 7.0 + u_time * (0.3 + 0.5 * hash11(x + 3.0)) - g.y / 24.0);
            float glyph = step(0.5, hash21(floor(vec2(fract(g.x), fract(g.y)) * vec2(3.0, 5.0)) + floor(g) * 7.0 + floor(u_time * 6.0))) * step(0.2, fract(g.x)) * step(0.2, fract(g.y));
            world = p_color * glyph * pow(fall, 5.0) + vec3(0.7, 1.0, 0.8) * glyph * step(0.96, fall); }
        else if (p_inside == 7) { float cl = fbm(d * 2.4 + vec2(u_time * 0.25, 0.0) + fbm(d * 5.0) * 0.6); world = mix(vec3(0.3, 0.55, 0.95), vec3(0.75, 0.87, 1.0), sat(d.y * 0.5 + 0.5)); world = mix(world, vec3(1.0), smoothstep(0.45, 0.75, cl)); }
        else { vec2 q = rot(t * 0.05) * d * 14.0; vec3 st = vec3(gl(length(fract(q) - 0.2 - 0.6 * hash22(floor(q))), 0.08) * step(0.6, hash21(floor(q))));
               world = vec3(0.02, 0.01, 0.07) + mix(p_color, p_color2, n) * fbm(q * 0.25) * 0.5 + st; }
        col = mix(col, world, sat(-rim * 14.0));
    }
    float flame = gl(rim, 0.05 + 0.08 * n2 * p_edge), outer = gl(max(rim, 0.0), 0.35 * p_edge) * n2;
    vec3 light = mix(p_color, p_color2, flame * flame) * flame * 1.4 + p_color * outer * 0.8;
    float spark = pow(sat(afbm(a - t * 2.2, 14.0, r * 4.0 - u_time * 3.0) * 1.9 - 0.9), 2.0) * gl(rim - 0.15, 0.25) * 3.0;
    light += p_color2 * spark * p_edge;
    return screen(col, light * step(0.001, open));
}
