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
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)); float t = u_time;
    float flick = noise(vec2(t * 9.0, 1.0)) * 0.6 + noise(vec2(t * 23.0, 5.0)) * 0.4 - 0.5;
    if (p_source == 1) flick = noise(vec2(t * 4.0, 1.0)) * 0.8 + noise(vec2(t * 11.0, 5.0)) * 0.5 - 0.65;
    if (p_source == 3) flick = (noise(vec2(t * 2.0, 1.0)) - 0.5) * 0.15;
    if (p_source == 4) flick = (hash11(floor(t * 5.0)) - 0.5) * 0.8;
    if (p_source == 5) { float n = floor(t * 1.3), k = fract(t * 1.3); flick = step(0.55, hash11(n)) * exp(-k * 9.0) * (0.5 + 0.5 * step(0.4, fract(k * 17.0))) * 3.0 - 0.35; }
    float amount = 1.0 + flick * p_flicker * 0.55;
    vec2 wob = vec2(noise(vec2(t * 5.0, 9.0)) - 0.5, noise(vec2(t * 6.0, 2.0)) - 0.5) * 0.02 * p_flicker;
    float r = length(d + wob) / (p_radius * (1.0 + flick * 0.12 * p_flicker));
    float fall = p_source == 3 ? smoothstep(1.0, 0.72, r) * (1.0 - 0.25 * gl(r - 0.45, 0.2)) : p_source == 5 ? 1.0 : exp(-r * r * 1.7);
    vec3 col = tex(uv);
    vec3 lit = col * (p_color * 1.25 + 0.1) * fall * amount * p_intensity * 1.15;
    vec3 ambient = col * (1.0 - p_dark) * vec3(0.7, 0.75, 1.0);
    vec3 o = ambient + lit + p_color * fall * fall * 0.12 * p_intensity * amount;
    if (p_flame != 0 && p_source != 5) {
        vec2 q = d / 0.05; q.x += sin(q.y * 2.0 - t * 9.0) * 0.12 * sat(-q.y);
        float shape = length(q * vec2(1.7 + 0.9 * sat(-q.y * 0.7), q.y < 0.0 ? 0.55 - 0.08 * flick : 1.3));
        o = screen(o, p_color * gl(length(d), 0.06) * 0.7 * amount);
        o = mix(o, mix(vec3(1.0, 0.98, 0.85), p_color, sat(shape * 1.4 - 0.4)), smoothstep(1.0, 0.7, shape));
        o = mix(o, vec3(0.25, 0.4, 1.0), smoothstep(0.5, 0.2, length((q - vec2(0.0, 0.45)) * vec2(2.0, 3.0))) * 0.7);
    }
    return o;
}
