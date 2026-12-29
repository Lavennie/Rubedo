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
    float k = smoothstep(0.0, 1.0, sat((u_time - p_start) / p_duration));
    float R = p_radius;
    if (p_motion == 1) R = mix(2.4, 0.0, k); else if (p_motion == 2) R = mix(0.0, 2.4, k);
    R = max(R, 1e-4); vec2 q = p / R; float d;
    if (p_shape == 0 || p_shape == 6) d = length(q) - 1.0;
    else if (p_shape == 1) d = sd_heart(q * 0.82 + vec2(0.0, 0.06)) * 1.2;
    else if (p_shape == 2) d = star_sd(q * 0.75, 5.0, 1.15, 0.52) / 0.75;
    else if (p_shape == 3) d = min(length(q - vec2(0.0, -0.4)) - 0.55, max(abs(q.x) - (0.17 + 0.28 * sat((q.y + 0.1) / 1.1)), max(-q.y - 0.25, q.y - 1.0)));
    else if (p_shape == 4) d = min(length(q - vec2(-0.72, 0.0)), length(q - vec2(0.72, 0.0))) - 1.0;
    else d = length(q) - 1.0;
    if (p_shape >= 7) { int ks[7] = int[](0, 9, 8, 4, 10, 6, 12); d = shape_sd(ks[p_shape - 7], q); }
    d *= R;
    float edge = p_soft * R * 0.5 + 1.0 / u_res.y;
    float out_ = smoothstep(-edge, edge, d);
    if (R < 0.002) out_ = 1.0;
    if (p_shape == 6) col = src(uv - (uv - vec2(p_center_x, p_center_y)) * 0.18 * (1.0 - sat(dot(q, q)))) * (1.0 - 0.35 * smoothstep(0.7, 1.0, length(q)));
    col = mix(col, p_color, out_ * p_opacity);
    if (p_shape == 5 && R > 0.02) {
        float px = 1.0 / u_res.y, in_ = 1.0 - out_;
        float cross_ = min(abs(p.x), abs(p.y)); float w = max(abs(p.x), abs(p.y)) > R * 0.5 ? 0.005 : 0.0012;
        col = mix(col, vec3(0.0), sat((w - cross_) / px + 0.5) * in_);
        float tick = max(abs(fract(p.x / (R * 0.1) + 0.5) - 0.5) * R * 0.1 - px, abs(p.y) - R * 0.03);
        tick = min(tick, max(abs(fract(p.y / (R * 0.1) + 0.5) - 0.5) * R * 0.1 - px, abs(p.x) - R * 0.03));
        col = mix(col, vec3(0.0), sat(0.5 - tick / px) * in_ * step(length(p), R * 0.5));
        col = mix(col, vec3(1.0, 0.1, 0.1), sat((0.004 - length(p)) / px));
        col = mix(col, vec3(0.0), sat((0.012 * R - abs(d)) / px + 0.5));
    }
    return col;
}
