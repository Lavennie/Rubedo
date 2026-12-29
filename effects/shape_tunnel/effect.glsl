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
    vec2 q = rel(uv, vec2(p_center_x, p_center_y)); vec3 col = tex(uv);
    float r = max(length(q), 1e-4), t = t_speed;
    vec2 e = rot(log(r) * p_twist * 1.5 + t * 0.2 * p_twist) * q;
    float m = p_shape == 0 ? length(e) : p_shape == 1 ? max(abs(e.x), abs(e.y)) : p_shape == 2 ? poly_sd(e, 3.0, 0.0) * 1.6 : p_shape == 3 ? poly_sd(e, 6.0, 0.0)
            : p_shape == 4 ? r / (0.7 + 0.3 * cos(5.0 * atan(e.x, -e.y))) : max(sd_heart(e / r * 1.0) * -1.0 + 1.0, 0.05) * r;
    if (p_shape >= 6) { int ks[6] = int[](0, 2, 3, 4, 5, 6); m = gauge(ks[p_shape - 6], e); }
    if (p_shape == 5) { float a = atan(e.x, -e.y); m = r / (1.0 - 0.28 * abs(a) / PI + 0.18 * sin(abs(a)) - 0.25 * gl(a, 0.35)); }
    float k = log(max(m, 1e-4)) * 4.0 - t * 2.0;
    float f = fract(k), aa = 4.0 / (max(m, 0.01) * u_res.y);
    float band = smoothstep(0.0, aa, f) * smoothstep(p_thickness + aa, p_thickness, f);
    float glow_ = gl(f - p_thickness * 0.5, p_thickness);
    vec3 c = mix(p_color, hsv2rgb(vec3(floor(k) * 0.13, 0.75, 1.0)), p_rainbow);
    float fade = mix(1.0, smoothstep(0.02, 0.45, r), p_fade) * smoothstep(p_radius * 0.8, p_radius + 0.001, r);
    col *= 1.0 - (1.0 - smoothstep(0.0, 0.5, r)) * p_fade * 0.6 * p_opacity * step(p_radius, 0.001);
    col = screen(col, c * glow_ * 0.5 * fade * p_opacity);
    return mix(col, c, band * fade * p_opacity);
}
