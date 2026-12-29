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

float caustic(vec2 p, float t) {
    vec2 w = p + 0.45 * vec2(noise(p * 0.9 + t * 0.35), noise(p * 0.9 + 5.0 - t * 0.3));
    vec3 v = voronoi(w, t * 1.3);
    return pow(sat(1.0 - (v.y - v.x) * 1.7), 4.0);
}
vec3 effect(vec2 uv) {
    float t = t_speed; vec2 p = uv * vec2(aspect(), 1.0);
    vec2 w = vec2(sin(uv.y * 18.0 + t * 2.0) + sin(uv.y * 41.0 - t * 3.1) * 0.5, cos(uv.x * 15.0 + t * 1.7)) * 0.0035 * p_wobble;
    vec3 col = src(uv + w);
    float fog_ = p_depth * (0.55 + 0.45 * uv.y);
    col *= mix(vec3(1.0), p_color * 1.4 + vec3(0.05, 0.25, 0.3), p_depth);
    col = mix(col, p_color * (1.0 - 0.65 * uv.y), fog_ * 0.55);
    float c = caustic(p * vec2(6.0, 8.0) + w * 30.0, t) * (1.0 - uv.y * 0.75);
    col += vec3(0.6, 0.95, 1.0) * c * 0.4 * p_caustics;
    vec2 from = vec2(aspect() * 0.55, -0.35); vec2 d = p - from; float a = atan(d.x, d.y);
    float ray = pow(sat(noise(vec2(a * 17.0 + t * 0.35, t * 0.2)) * noise(vec2(a * 41.0 - t * 0.5, 7.0)) * 2.4), 2.0);
    col = screen(col, vec3(0.65, 0.95, 1.0) * ray * sat(1.15 - uv.y) * p_rays * 0.65);
    for (int i = 0; i < 40; i++) {
        float f = float(i); if (f >= p_bubbles * 22.0) break;
        vec2 h = hash22(vec2(f, 2.0)); float s = 0.006 + 0.022 * h.x * h.x * h.x;
        vec2 at = vec2(h.y * aspect() + sin(u_time * 2.0 + f) * 0.012, 1.1 - fract(h.x * 7.0 + t * (0.07 + s * 4.0)) * 1.25);
        vec2 e = p - at; float r = length(e) / s; if (r > 1.2) continue;
        col += (vec3(0.75, 0.95, 1.0) * smoothstep(0.55, 1.0, r) * 0.6 + gl(length(e / s + 0.4), 0.22)) * sat((1.0 - r) * s * u_res.y);
    }
    vec2 g = p * 26.0 + vec2(t * 0.25, -t * 0.12); vec2 h = hash22(floor(g));
    col += gl(length(fract(g) - 0.2 - 0.6 * h), 0.06) * step(0.8, hash21(floor(g) + 2.0)) * p_specks * 0.35;
    return col * (1.0 - 0.45 * p_depth * pow(length(uv - 0.5) * 1.25, 3.0));
}
