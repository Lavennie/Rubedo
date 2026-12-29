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
    vec2 p = uv * vec2(aspect(), 1.6) / p_size; p.x -= t_speed;
    float n = fbm(p * 1.6 + vec2(0.0, fbm(p * 0.8) * 0.6));
    float e = 0.02 + p_soft * 0.2;
    float shade = smoothstep(0.5 - e, 0.5 + e, n) * smoothstep(p_from_y - 0.05, p_from_y + 0.05, uv.y);
    vec3 col = tex(uv);
    vec3 dark = col * mix(vec3(1.0), p_color * 1.3, p_strength_) * (1.0 - 0.3 * p_strength_);
    vec3 lit = screen(col, p_color2 * 0.22 * p_sun * col);
    lit = mix(lit, lit * (0.85 + p_color2 * 0.35), p_sun);
    return mix(lit, dark, shade);
}
