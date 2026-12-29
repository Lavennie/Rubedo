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

float level(vec2 uv) {
    vec3 b = vec3(0.0); float R = 0.007 * p_smooth_;
    for (int i = 0; i < 16; i++) { float a = float(i) * 2.39996, r = sqrt((float(i) + 0.5) / 16.0); b += src(uv + vec2(cos(a) / aspect(), sin(a)) * r * R); }
    return floor(sat(luma(b / 16.0)) * float(p_layers) * 0.999);
}
vec3 effect(vec2 uv) {
    float n = float(p_layers - 1);
    float l = level(uv);
    vec2 drift = vec2(sin(u_time * 0.8 + l), cos(u_time * 0.6 + l * 2.0)) * 0.006 * p_float_;
    l = level(uv + drift);
    float higher = level(uv - vec2(0.009 / aspect(), 0.013) * p_depth), far = level(uv - vec2(0.018 / aspect(), 0.026) * p_depth);
    vec3 c = mix(p_color, p_color2, l / max(n, 1.0));
    vec3 own = src(uv); c = mix(c, own * (0.35 + 0.75 * (l + 0.5) / float(p_layers)) / max(luma(own), 0.12), p_original);
    float shade = step(l + 0.5, higher) * 0.3 + step(l + 0.5, far) * 0.16;
    c *= 1.0 - shade * min(p_depth, 1.0);
    c *= 1.0 + step(higher + 0.5, l) * 0.12;
    c += (fbm(uv * u_res / (2.2 * max(u_scale, 0.3))) - 0.5) * 0.22 * p_grain;
    return c;
}
