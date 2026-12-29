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

vec2 f(float s, float t) {
    float a = s * TAU;
    if (p_curve == 0) return vec2(s * 2.6 - 1.3, -sin(s * p_param * TAU - t * 2.0) * 0.55);
    if (p_curve == 1) return vec2(16.0 * pow(sin(a), 3.0), -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))) / 16.0;
    if (p_curve == 2) return vec2(cos(a * (p_param + 1.0) + t), sin(a * (p_param + 1.0) + t)) * s;
    if (p_curve == 3) return vec2(cos(a), sin(a)) * cos(p_param * a + t * 0.6);
    if (p_curve == 4) { float u = s * 12.0 * PI, r = exp(cos(u)) - 2.0 * cos(4.0 * u) - pow(sin(u / 12.0), 5.0); return vec2(sin(u), -cos(u)) * r / 3.6; }
    if (p_curve == 5) return vec2(sin(a * p_param + t * 0.5), sin(a * (p_param + 1.0)));
    float u = a * 2.0; return vec2(cos(u) + 0.6 * cos(u * (p_param - 0.5) + t), sin(u) - 0.6 * sin(u * (p_param - 0.5) + t)) / 1.6;
}
vec3 effect(vec2 uv) {
    vec2 q = rel(uv, vec2(p_center_x, p_center_y)) / p_radius; vec3 col = tex(uv);
    float px = 1.0 / (p_radius * u_res.y), k = p_draw > 0.0 ? sat(u_time / p_draw) : 1.0;
    if (p_axes > 0.0 && abs(q.x) < 1.45 && abs(q.y) < 1.2) {
        vec2 g = abs(fract(q * 4.0 + 0.5) - 0.5) / 4.0;
        float grid = sat(1.0 - min(g.x, g.y) / px), ax = sat(1.6 - min(abs(q.x), abs(q.y)) / px);
        float fade = smoothstep(1.45, 1.1, abs(q.x)) * smoothstep(1.2, 0.9, abs(q.y));
        col *= 1.0 - 0.3 * p_axes * fade;
        col = mix(col, vec3(1.0), (grid * 0.22 + ax * 0.75) * p_axes * fade * sat(k * 4.0));
        float arrow = max(sat(1.0 - (abs(q.y) - (1.45 - q.x) * 0.45) / px) * step(1.33, q.x) * step(q.x, 1.45), sat(1.0 - (abs(q.x) - (q.y + 1.2) * 0.45) / px) * step(q.y, -1.08) * step(-1.2, q.y));
        col = mix(col, vec3(1.0), arrow * p_axes);
    }
    if (dot(q, q) > 3.2) return col;
    float d = 1e3; int N = p_curve == 4 ? 700 : 300; vec2 a = f(0.0, u_time), tip = a;
    for (int i = 1; i <= N; i++) {
        float s = float(i) / float(N); if (s > k) break;
        vec2 b = f(s, u_time); d = min(d, seg(q, a, b)); a = b; tip = b;
    }
    d *= p_radius;
    float w = 0.0028 * p_width;
    col = screen(col, p_color * (gl(d, w * 5.0) * 0.55) * p_glow_amount);
    col = mix(col, mix(p_color, vec3(1.0), 0.25), sat((w - d) * u_res.y + 0.5));
    if (k < 1.0 && k > 0.0) col = screen(col, vec3(gl(length(q - tip) * p_radius, w * 4.0)));
    return col;
}
