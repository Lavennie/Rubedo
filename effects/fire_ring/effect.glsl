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
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)) / p_radius; float t = t_speed;
    float sq = max(0.1, 1.0 - p_tilt);
    vec3 col = tex(uv);
    if (abs(d.x) > 2.2 || abs(d.y) > 2.6) return col;
    float open = p_draw > 0.0 ? sat(u_time / p_draw) : 1.0;
    // flames lick straight up from every point of the ring below this pixel
    float fire = 0.0, core = 0.0;
    float H = 0.34 * p_height;
    for (int i = 0; i < 10; i++) {
        float k = float(i) / 10.0;
        float n = fbm(d * vec2(4.0, 3.0) + vec2(0.0, t * 4.0)), n2 = fbm(d * 9.0 + vec2(3.0, t * 7.0));
        vec2 q = d + vec2((n2 - 0.5) * 0.16 * k, k * H); vec2 e = vec2(q.x, q.y / sq);
        float r = length(e), a = atan(e.y, e.x);
        float lit = step(fract((a + PI * 0.5) / TAU), open + 1e-4);
        float w = 0.085 * (1.0 - k * 0.75);
        float ring = gl((r - 1.0) * mix(1.0, sq, abs(sin(a))), w) * lit;
        float v = ring * sat((n * 1.9 - 0.25) * (1.0 - k * 0.55) + (1.0 - k) * 0.3);
        fire = max(fire, v * (1.0 - k * 0.35));
        if (i < 3) core = max(core, ring * sat(n2 * 1.8 - 0.45));
    }
    vec2 e = vec2(d.x, d.y / sq); float r = length(e);
    col *= 1.0 + p_color * gl(r - 1.0, 0.55) * 0.7 * open;
    col = screen(col, p_color * (gl(r - 1.0, 0.28) * 0.3 + smoothstep(1.1, 0.0, r) * p_middle * 0.6) * open);
    vec3 flame = mix(p_color * vec3(0.8, 0.45, 0.4), mix(p_color, p_color2, sat(core * 1.3 + fire - 0.7)), sat(fire * 1.6));
    col = mix(col, flame, sat(fire * 1.7));
    col = screen(col, p_color2 * core * 0.55);
    for (int i = 0; i < 46; i++) {
        float f = float(i); if (f >= p_sparks * 23.0) break;
        vec2 h = hash22(vec2(f, 5.0)); float life = fract(t * (0.4 + 0.5 * h.y) + h.x), a = h.x * TAU + floor(t * (0.4 + 0.5 * h.y) + h.x) * 2.4;
        if (fract((a + PI * 0.5) / TAU) > open) continue;
        vec2 at = vec2(cos(a), sin(a) * sq) + vec2(sin(life * 8.0 + f) * 0.07, -life * (0.5 + h.y * 0.7) * p_height);
        col = screen(col, p_color2 * gl(length(d - at), 0.012) * (1.0 - life) * 1.8);
    }
    return col;
}
