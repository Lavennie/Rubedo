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
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c);
    if (p_style == 4) d.y *= 2.8;
    float k = fract(t_speed), r = length(d), a = atan(d.y, d.x); vec2 dir = d / max(r, 1e-4);
    float push = 0.0, ring = 0.0;
    for (int i = 0; i < p_rings; i++) {
        float kk = fract(t_speed - 0.09 * float(i)); if (t_speed - 0.09 * float(i) < 0.0) continue;
        float x = (r - kk * p_reach) / (p_width * (p_style == 3 ? 0.5 : 1.0)), f = (1.0 - kk);
        float e = exp(-x * x) * f;
        push += x * e;
        if (p_style == 1) e *= 0.3 + 2.2 * smoothstep(0.3, 0.75, afbm(a, 9.0, r * 9.0 - u_time * 5.0));
        if (p_style == 2) e = exp(-x * x * 6.0) * f + step(0.68, afbm(a, 22.0, floor(u_time * 14.0))) * e * 1.6;
        if (p_style == 4) e *= smoothstep(0.35, 0.65, afbm(a, 13.0, r * 22.0)) * 2.0;
        ring += e;
    }
    vec2 o = dir * push * p_strength_px * u_scale * 2.0 / u_res;
    vec3 col = p_style == 0 ? src(uv - o) : vec3(src(uv - o * 1.15).r, src(uv - o).g, src(uv - o * 0.85).b);
    if (p_style == 2) col = mix(col, col.brg, sat(ring * 1.5));
    col += p_color * ring * p_flash * (p_style == 1 || p_style == 2 ? 3.0 : p_style == 4 ? 1.6 : 1.0);
    if (p_style == 4) {
        float dust = fbm(d * 11.0 - dir * u_time * 1.5);
        col = mix(col, p_color * 0.75, sat(gl(r - p_reach * k * 0.8, 0.07 + 0.1 * k) * (dust * 2.2 - 0.6) * (1.0 - k)));
        vec3 v = voronoi(d * 11.0, 0.0);
        col = mix(col, vec3(0.05), smoothstep(0.08, 0.0, v.y - v.x) * smoothstep(p_reach * 0.25, 0.0, r + 0.1 * noise(d * 30.0)) * (1.0 - k * k));
    }
    return col;
}
