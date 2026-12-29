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
    vec2 ab = B - A; float L = max(length(ab), 0.01); vec2 dir = ab / L, n = vec2(-dir.y, dir.x);
    float s = dot(p - A, dir) / L, y = dot(p - A, n) - p_curve * sin(sat(s) * PI) * L * 0.3;
    vec3 col = tex(uv) * (1.0 - p_dark * 0.65), light = vec3(0.0);
    if (s < -0.02 || s > 1.02) return col;
    for (int i = 0; i < p_count; i++) {
        float f = float(i); vec2 h = hash22(vec2(f, 3.0));
        float lane = (h.x - 0.5) * p_spread * 0.5 * (0.35 + 0.65 * s);
        float back = h.x > 0.5 ? -1.0 : 1.0;
        float way = p_colors == 0 ? back : 1.0;
        float head = fract(h.y + t_speed * way * (0.35 + 0.4 * hash11(f + 1.0))) * (1.0 + p_tail * 2.0) - p_tail;
        if (way < 0.0) head = head; float behind = (head - s) * way;
        if (behind < 0.0 || behind > p_tail) continue;
        float fade = pow(1.0 - behind / p_tail, 1.3), w = 0.0024 * p_width * (0.5 + hash11(f + 2.0));
        float d = y - lane - 0.006 * sin(s * 7.0 + f);
        vec3 c = p_colors == 0 ? (back < 0.0 ? vec3(1.0, 0.95, 0.75) : vec3(1.0, 0.12, 0.08)) : p_colors == 1 ? hsv2rgb(vec3(h.y, 0.85, 1.0)) : (i % 2 == 0 ? p_color : p_color2);
        light += (c * (gl(d, w) * 1.3 + gl(d, w * 5.0) * 0.4) + vec3(gl(d, w * 0.5) * 0.6)) * fade * smoothstep(-0.02, 0.08, s) * smoothstep(1.02, 0.92, s);
    }
    return screen(col, sat(light));
}
