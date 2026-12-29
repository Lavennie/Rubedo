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
    vec2 ab = B - A; float L = max(length(ab), 0.02); vec2 dir = ab / L, n = vec2(-dir.y, dir.x);
    vec3 col = tex(uv); float age = u_time - p_start;
    if (age < 0.0) return col;
    float out_ = sat(age * 1.8), in_ = 0.0;
    if (p_duration > 0.0) { in_ = max(age - p_duration, 0.0) * 1.8; if (in_ > 1.1) return col; }
    float x = dot(p - A, dir) / L, y = dot(p - A, n) / L, t = t_speed;
    vec2 mid = p - (A + dir * L * 0.6);
    float live = out_ * sat(1.0 - in_);
    col *= 1.0 + p_color * exp(-dot(mid, mid) / (L * L * 0.4)) * p_light * 0.8 * live * (p_kind == 3 || p_kind == 4 ? 0.0 : 1.0);
    if (x > -0.05 && x < 1.25) {
        float w = (0.012 + 0.2 * pow(sat(x), 0.9)) * p_width;
        float n1 = fbm(vec2(x * 7.0 - t * 7.0, y / w * 1.4)), n2 = fbm(vec2(x * 16.0 - t * 12.0, y / w * 3.0 + 9.0));
        float yy = y + (n1 - 0.5) * w * 1.4 * p_turb;
        float side = abs(yy) / w;
        float body = sat(1.15 - side) * smoothstep(out_ * 1.15, out_ * 1.15 - 0.25, x) * smoothstep(in_ - 0.1, in_ + 0.15, x) * smoothstep(-0.02, 0.05, x);
        float tail = smoothstep(1.2, 0.55, x + (n2 - 0.5) * 0.55);
        float m = sat(body * tail * (0.4 + 1.6 * n2) * 1.7);
        float heat = sat((1.0 - side) * (1.3 - x) + (n2 - 0.5) * 0.9);
        vec3 c = mix(p_color * vec3(0.75, 0.6, 0.6), p_color, sat(heat * 2.0));
        c = mix(c, p_color2, sat(heat * 2.0 - 0.8));
        if (p_kind == 4) c = mix(vec3(0.03, 0.0, 0.06), p_color + p_color2 * pow(sat(n2 * 2.0 - 0.9), 2.0), sat(side + n1 - 0.5));
        if (p_kind == 3 || p_kind == 4) col = mix(col, c, m * 0.94);
        else { col = mix(col, c, m); col = screen(col, p_color2 * m * heat * 0.45); }
        if (p_kind == 2) { vec2 g = vec2(x * 30.0 - t * 14.0, yy / w * 5.0); float flake = gl(length(fract(g) - 0.5), 0.14) * step(0.82, hash21(floor(g))); col = screen(col, vec3(flake) * body * tail * 1.6); }
    }
    col = screen(col, p_color2 * gl(length(p - A), 0.025) * live);
    return col;
}
