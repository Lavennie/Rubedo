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

vec3 look(vec2 uv) {
    vec3 c = tex(uv); float l = luma(c); vec2 px = vec2(2.0 * u_scale) / u_res;
    float gx = luma(src(uv + vec2(px.x, 0.0))) - luma(src(uv - vec2(px.x, 0.0))), gy = luma(src(uv + vec2(0.0, px.y))) - luma(src(uv - vec2(0.0, px.y)));
    float e = length(vec2(gx, gy));
    if (p_look == 0) { vec3 b = vec3(0.0); for (int i = 0; i < 8; i++) b += src(uv + vec2(cos(float(i) * 0.785), sin(float(i) * 0.785)) * px * 3.0); float s = 1.0 - luma(b / 8.0);
        return vec3(0.02, 0.05, 0.09) + vec3(0.55, 0.8, 0.95) * (s * s * 0.75 + e * 2.4) + (hash21(uv * u_res + u_time) - 0.5) * 0.05; }
    if (p_look == 1) return vec3(smoothstep(0.02, 0.98, l));
    if (p_look == 2) { float ink_ = sat(1.0 - e * 4.0); float hatch = step(0.5, fract((uv.x * aspect() + uv.y) * 90.0)) * smoothstep(0.55, 0.15, l);
        return vec3(0.96, 0.94, 0.9) * (ink_ - hatch * 0.35) - (noise(uv * u_res * 0.6) - 0.5) * 0.08; }
    if (p_look == 3) return c * 0.08 + sat(e * 4.0) * hsv2rgb(vec3(fract(atan(gy, gx) / TAU + u_time * 0.1), 0.85, 1.0));
    if (p_look == 4) { float x = sat(l + 0.08 * (c.r - c.b)); return sat(vec3(x * 3.0 - 1.0, x * 3.0 - 2.0, x < 0.33 ? x * 3.0 : 1.0 - (x - 0.33) * 3.0)) + vec3(0.1, 0.0, 0.25) * (1.0 - x); }
    if (p_look == 5) return vec3(0.1, 1.0, 0.25) * (pow(l, 0.6) + (hash21(uv * u_res + fract(u_time) * 100.0) - 0.5) * 0.3) * (1.0 - 0.7 * pow(length(uv - 0.5) * 1.2, 2.0)) * (0.9 + 0.1 * sin(uv.y * 600.0));
    if (p_look == 6) { vec2 g = abs(fract(uv * vec2(aspect(), 1.0) * 14.0) - 0.5); return vec3(0.04, 0.18, 0.42) + vec3(0.06) * step(0.46, max(g.x, g.y)) + vec3(0.8, 0.92, 1.0) * sat(e * 3.0); }
    return 1.0 - c;
}
vec3 effect(vec2 uv) {
    float k = sat((u_time - p_start) / p_duration), a = radians(p_angle), d;
    vec2 p = rel(uv, vec2(p_center_x, p_center_y));
    float span = abs(cos(a)) * aspect() + abs(sin(a));
    float along = dot((uv - 0.5) * vec2(aspect(), 1.0), vec2(cos(a), sin(a)));
    if (p_reveal == 0) d = along - mix(-span * 0.5 - 0.02, span * 0.5 + 0.02, k);
    else if (p_reveal == 1) d = length(p) - k * 2.2;
    else if (p_reveal == 2) { float s = fract(max(u_time - p_start, 0.0) / p_duration); float x = s < 0.5 ? s * 2.0 : 2.0 - s * 2.0; d = abs(along - (x - 0.5) * span) - 0.13; }
    else if (p_reveal == 3) d = -1.0;
    else d = 0.5 - energy(uv, 0.0);
    if (p_reveal != 3 && p_reveal != 4 && u_time < p_start) d = 1.0;
    float inside = sat(0.5 - d * u_res.y);
    if (p_reverse != 0) inside = 1.0 - inside;
    vec3 col = inside > 0.0 ? mix(tex(uv), look(uv), inside) : tex(uv);
    float live = p_reveal == 2 ? step(p_start, u_time) : p_reveal < 2 ? step(0.001, k) * step(k, 0.999) : p_reveal == 4 ? 1.0 : 0.0;
    float noisy = p_reveal == 4 ? 0.0 : d;
    if (p_reveal != 4) col = screen(col, p_color * (gl(noisy, 0.006) + gl(noisy, 0.04) * 0.45) * p_edge * live);
    return col;
}
