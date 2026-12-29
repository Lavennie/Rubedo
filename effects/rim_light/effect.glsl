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

float rim(vec2 uv, vec2 dir, float w) {
    float here = 0.0, limit = mix(0.45, 0.05, p_sensitivity);
    vec3 me = tex(uv);
    for (int i = 1; i <= 8; i++) {
        float k = float(i) / 8.0; vec3 o = src(uv + dir * w * k / u_res);
        here += smoothstep(limit, limit * 2.0, length(me - o)) * (1.0 - k * 0.6);
    }
    return sat(here / 3.2);
}
vec3 effect(vec2 uv) {
    float a = radians(p_angle) + t_speed * TAU * 0.2, w = p_width * u_scale * 1.5, m = energy(uv, 1.0);
    vec2 dir = vec2(cos(a), sin(a));
    vec3 col = tex(uv);
    float one = rim(uv, dir, w), two = rim(uv, -dir, w);
    float halo = 0.0;
    for (int i = 0; i < 8; i++) { float b = float(i) * 0.785; halo += rim(uv + vec2(cos(b), sin(b)) * w * 1.3 / u_res, dir, w); }
    halo /= 8.0;
    vec3 o = col * (1.0 - p_dim * 0.7);
    vec3 light = p_color * (one * p_intensity + halo * p_glow_amount * 0.7) + p_color2 * two * p_bounce * p_intensity * 0.8;
    o = o + light * (0.45 + col * 0.7);
    return mix(col, o, m);
}
