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

float inside_(vec2 uv) {      // signed distance, negative inside the cut-out
    if (u_has_field == 1) return (0.45 - energy(uv, 0.0));
    return length(rel(uv, vec2(p_center_x, p_center_y))) - p_radius;
}
float shape(vec2 uv, float border) {
    if (u_has_field == 0) return sat(0.5 - (inside_(uv) - border) * u_res.y);
    float best = energy(uv, 0.0);
    for (int i = 0; i < 24 && border > 0.0; i++) { float a = float(i) * 0.2618, r = i % 2 == 0 ? 1.0 : 0.55;
        best = max(best, energy(uv + vec2(cos(a) / aspect(), sin(a)) * border * r, 0.0)); }
    return smoothstep(0.35, 0.55, best);
}
vec3 effect(vec2 uv) {
    float k = p_pop > 0.0 ? sat(u_time / p_pop) : 1.0, bounce = k + 0.35 * sin(k * PI);
    vec3 col = tex(uv);
    if (p_bg_blur > 0.0) { vec3 b = vec3(0.0); for (int i = 0; i < 32; i++) { float a = float(i) * 2.39996, r = sqrt((float(i) + 0.5) / 32.0);
            b += src(uv + vec2(cos(a) / aspect(), sin(a)) * r * 0.03 * p_bg_blur * k); } col = b / 32.0; }
    col *= 1.0 - p_bg_dim * 0.7 * k;
    vec2 c = vec2(p_center_x, p_center_y);
    float scale = 1.0 + p_lift * bounce, ang = radians(p_tilt) * bounce;
    vec2 q = unrel(rot(ang) * rel(uv, c) / scale, c);
    q = unrel(rot(-ang) * rel(uv, c) / scale, c);
    vec2 sh = unrel(rot(-ang) * (rel(uv, c) - vec2(0.018, 0.026) * bounce) / scale, c);
    float soft = 0.0;
    for (int i = 0; i < 8; i++) soft += shape(sh + vec2(cos(float(i) * 0.785) / aspect(), sin(float(i) * 0.785)) * 0.012, p_border);
    col *= 1.0 - p_shadow * soft / 8.0 * 0.75 * k;
    col = mix(col, p_color, shape(q, p_border * k));
    float body = shape(q, 0.0);
    return mix(col, src(q), body);
}
