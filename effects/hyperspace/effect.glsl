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
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c); float r = length(d), a = atan(d.y, d.x);
    float k = p_charge > 0.0 ? sat(u_time / p_charge) : 1.0, A = p_amount * k * k;
    vec3 col = vec3(0.0); float total = 0.0;
    float stretch = 0.45 * p_streak * A * smoothstep(p_radius * 0.5, p_radius + 0.35, r);
    for (int i = 0; i < 24; i++) { float s = float(i) / 23.0; float w = 1.0 - s * 0.7;
        vec3 sm = src(c + (uv - c) * (1.0 - stretch * s));
        col += vec3(src(c + (uv - c) * (1.0 - stretch * s * 1.06)).r, sm.g, src(c + (uv - c) * (1.0 - stretch * s * 0.94)).b) * w; total += w; }
    col /= total;
    col *= 1.0 - A * 0.45;
    col += p_color * pow(luma(col), 2.0) * A;
    float light = 0.0;
    if (p_stars > 0) {
        float n = float(p_stars), slot = (a / TAU + 0.5) * n, i = mod(floor(slot), n); vec2 h = hash22(vec2(i, 3.0));
        float across = abs(fract(slot) - 0.5) * TAU / n * r;
        float ph = fract(h.x + t_speed * (0.4 + h.y * 0.5));
        float head = ph * ph * 1.5 + p_radius, len = 0.02 + ph * ph * 0.6 * A;
        float along = smoothstep(head - len, head, r) * smoothstep(head + 0.004, head, r);
        light = gl(across, 0.0008 + 0.0026 * r) * along * sat(k * 2.0) * p_amount * (0.4 + h.y);
    }
    col = screen(col, mix(p_color, vec3(1.0), sat(light)) * sat(light * 1.6));
    col = screen(col, p_color * gl(r, 0.05 + 0.2 * A) * A * 0.6);
    float t = u_time - p_charge;
    if (p_charge > 0.0 && t > 0.0) col = screen(col, vec3(exp(-t * 4.0) * p_flash * p_amount));
    return col;
}
