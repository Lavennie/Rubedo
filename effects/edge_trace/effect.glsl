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

float edge(vec2 uv, float w) {
    vec2 px = vec2(w) / u_res;
    float a = luma(src(uv + vec2(px.x, 0.0))) - luma(src(uv - vec2(px.x, 0.0))), b = luma(src(uv + vec2(0.0, px.y))) - luma(src(uv - vec2(0.0, px.y)));
    float limit = mix(0.4, 0.03, p_sensitivity);
    return smoothstep(limit, limit * 2.0, length(vec2(a, b)));
}
vec3 effect(vec2 uv) {
    vec3 col = tex(uv); float a = radians(p_angle);
    float span = abs(cos(a)) * aspect() + abs(sin(a));
    float along = dot((uv - 0.5) * vec2(aspect(), 1.0), vec2(cos(a), sin(a))) / span + 0.5;
    along += (noise(uv * vec2(aspect(), 1.0) * 5.0) - 0.5) * 0.22;
    float t = u_time / p_speed_; if (p_loop != 0) t = fract(t / (1.0 + p_trail)) * (1.0 + p_trail);
    float behind = t * 1.15 - 0.07 - along;
    float lit = behind >= 0.0 ? max(exp(-behind / max(p_trail, 0.01) * 2.0), p_keep != 0 ? 0.6 : 0.0) : 0.0;
    float m = energy(uv, 1.0);
    float thin = edge(uv, 1.6 * u_scale * p_width + 0.6), halo = 0.0;
    for (int i = 0; i < 12; i++) { float b = float(i) * 2.39996, r = sqrt((float(i) + 0.5) / 12.0);
        halo += edge(uv + vec2(cos(b), sin(b)) * r * 12.0 * u_scale * p_width / u_res, 1.6 * u_scale + 0.6); }
    halo /= 12.0;
    vec3 c = mix(p_color, hsv2rgb(vec3(fract(along * 1.5 - u_time * 0.2), 0.85, 1.0)), p_rainbow);
    col *= 1.0 - p_dim * 0.7 * m;
    col = screen(col, c * (halo * 1.1 + gl(behind - 0.02, 0.05) * halo) * lit * m);
    return mix(col, mix(c, vec3(1.0), gl(behind, 0.05) * 0.8), sat(thin * lit * 1.3) * m);
}
