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
    vec3 col = tex(uv); float k = moment(p_duration, p_every);
    if (k >= 1.0) return col;
    float env = sin(sat(k) * PI);
    vec2 d = rel(uv, vec2(p_center_x, p_center_y));
    vec2 q = rot(k * p_turn * PI) * d; float r = length(q), a = atan(q.y, q.x), R = p_radius * (0.35 + 0.65 * env);
    float n = float(p_points), slot = TAU / n, b = mod(a + slot * 0.5, slot) - slot * 0.5;
    float across = abs(sin(b)) * r, along = cos(b) * r;
    float ray = gl(across, 0.0035 + 0.01 * R * sat(1.0 - along / R)) * sat(1.0 - along / R);
    float star = ray * 1.6 + gl(r, R * 0.12) * 1.4 + gl(r, R * 0.45) * 0.45;
    col = screen(col, sat((mix(p_color, vec3(1.0), sat(star - 0.6)) * star) * env));
    col = screen(col, p_color * gl(r - p_radius * k * 1.5, 0.006 + 0.01 * k) * (1.0 - k) * p_ring);
    if (p_sweep > 0.0) { float s = dot(uv - 0.5, vec2(0.85, 0.5)) - (k * 1.8 - 0.9); col = screen(col, p_color * (gl(s, 0.05) + gl(s - 0.11, 0.015)) * p_sweep * 0.6); }
    return col;
}
