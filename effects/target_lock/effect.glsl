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
    vec2 p = rel(uv, vec2(p_center_x, p_center_y)); vec3 col = tex(uv);
    float k = p_lock > 0.0 ? sat(u_time / p_lock) : 1.0, locked = step(0.999, k);
    float wander = (1.0 - k) * (1.0 - k);
    p -= vec2(sin(u_time * 9.0), cos(u_time * 7.3)) * wander * 0.12;
    float R = p_radius * (1.0 + wander * 1.6), w = 0.0022 * p_width, r = length(p), a = atan(p.y, p.x), t = t_speed;
    float m = 0.0, blink = locked > 0.5 ? 1.0 : step(0.35, fract(u_time * 6.0));
    vec2 q = abs(p);
    if (p_style == 0 || p_style == 2 || p_style == 3) {
        float s = R, L = R * (p_style == 3 ? 0.28 : 0.45);
        float corner = max(abs(max(q.x, q.y) - s) - w, L - min(q.x, q.y) - (s - 2.0 * L));
        corner = max(abs(max(q.x, q.y) - s) - w, (s - L) - min(q.x, q.y));
        m = ink(corner);
    }
    if (p_style == 0) {
        float ring = max(abs(r - R * 0.62) - w, -(abs(fract(a / TAU * 4.0 + t * 0.35) - 0.5) - 0.18) * r);
        m = max(m, ink(ring));
        m = max(m, ink(max(min(q.x, q.y) - w * 0.7, max(R * 0.18 - max(q.x, q.y), max(q.x, q.y) - R * 0.42))));
        m = max(m, ink(r - w * 1.6) * locked);
        float tri = poly_sd(rot(PI) * (vec2(q.x, p.y) - vec2(0.0, -R * 1.3)), 3.0, R * 0.09);
        m = max(m, ink(tri) * locked);
    } else if (p_style == 1) {
        m = max(m, ink(abs(r - R) - w * 0.6));
        float ticks = max(abs(r - R * 1.12) - R * 0.04, abs(fract(a / TAU * 48.0 + t * 0.6) - 0.5) * r * TAU / 48.0 - w * 0.5);
        m = max(m, ink(ticks) * 0.8);
        float arc = max(abs(r - R * 1.28) - w * 2.2, -sin(a * 2.0 - t * 3.0) * r + r * 0.4);
        m = max(m, ink(arc));
        float sweep = fract((a + t * 2.5) / TAU);
        col = mix(col, p_color, pow(sweep, 5.0) * step(r, R) * 0.5);
        m = max(m, ink(abs(p.y - sin(t * 2.0) * R * 0.85) - w * 0.6) * step(r, R) * 0.9);
    } else if (p_style == 2) {
        m = max(m, ink(max(min(q.x, q.y) - w * 0.6, max(q.x, q.y) - R * 0.16)));
        m = max(m, ink(abs(r - R * 0.3) - w * 0.6) * locked);
    } else {
        for (int i = 0; i < 9; i++) {
            vec2 h = hash22(vec2(float(i), 3.0)) - 0.5; vec2 at = h * R * 1.3 + 0.004 * vec2(sin(u_time * 3.0 + float(i)), cos(u_time * 2.0 + float(i)));
            m = max(m, ink(length(p - at) - w * 1.2) * step(float(i) / 9.0, k));
        }
    }
    if (p_readouts > 0.0) {
        vec2 z = p - vec2(R * 1.22, -R * 0.7);
        for (int i = 0; i < 5; i++) {
            vec2 e = z - vec2(0.0, float(i) * R * 0.2);
            float len = R * (0.2 + 0.55 * hash11(float(i) + floor(u_time * (locked > 0.5 ? 2.0 : 9.0)) * 0.7));
            float bar = max(abs(e.y) - R * 0.045, max(-e.x, e.x - len));
            float cut = step(0.3, fract(e.x / (R * 0.07)));
            m = max(m, ink(bar) * cut * p_readouts * sat(k * 3.0 - float(i) * 0.3));
        }
    }
    vec3 c = p_style == 2 && locked > 0.5 ? vec3(0.25, 1.0, 0.35) : p_color;
    col = mix(col, vec3(0.0), ink(abs(r - R) - R * 0.0) * 0.0);
    col = screen(col, c * m * blink * 0.4);
    return mix(col, c, m * blink);
}
