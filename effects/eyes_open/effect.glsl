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
    float k = sat((u_time - p_start) / p_duration), open, haze;
    if (p_motion == 0) { open = k < 0.35 ? sin(k / 0.35 * PI) * 0.35 : k < 0.55 ? sin((k - 0.35) / 0.2 * PI) * 0.55 : smoothstep(0.55, 1.0, k); haze = 1.0 - smoothstep(0.45, 1.0, k); }
    else if (p_motion == 1) { open = k < 0.4 ? 1.0 - 0.6 * sin(k / 0.4 * PI) : k < 0.65 ? 1.0 - 0.8 * sin((k - 0.4) / 0.25 * PI) : 1.0 - smoothstep(0.65, 1.0, k); haze = smoothstep(0.0, 0.8, k); }
    else if (p_motion == 2) { float f = fract(max(u_time - p_start, 0.0) / p_duration); open = 1.0 - pow(sin(sat(f / 0.3) * PI), 2.0); haze = (1.0 - open) * 0.6; }
    else { open = 0.82 + 0.12 * sin(u_time * 1.3); haze = 0.6 + 0.4 * sin(u_time * 2.1); }
    float blur = haze * p_blur * 0.022;
    vec2 ghost = p_motion == 3 ? vec2(sin(u_time * 1.7), cos(u_time * 1.1) * 0.4) * 0.025 * p_blur : vec2(0.0);
    vec3 col = vec3(0.0);
    for (int i = 0; i < 24; i++) { float a = float(i) * 2.39996, r = sqrt((float(i) + 0.5) / 24.0);
        col += src(uv + vec2(cos(a) / aspect(), sin(a)) * r * blur + ghost * float(i % 2)); }
    col /= 24.0;
    float x = (uv.x - 0.5) * 2.0, curve = sqrt(max(0.0, 1.0 - x * x * 0.62));
    float half_ = open * 0.95 * curve - 0.02 * (1.0 - open);
    float shut = smoothstep(half_ - 0.03 - 0.14 * open, half_ + 0.04, abs(uv.y - 0.5));
    if (open >= 0.995) shut = 0.0;
    return mix(col, p_color, shut * p_lids);
}
