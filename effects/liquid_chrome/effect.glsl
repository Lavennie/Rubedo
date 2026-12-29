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

float h_(vec2 uv) {
    vec3 b = vec3(0.0);
    for (int i = 0; i < 16; i++) { float a = float(i) * 2.39996, r = sqrt((float(i) + 0.5) / 16.0); b += src(uv + vec2(cos(a) / aspect(), sin(a)) * r * 0.022); }
    vec2 p = uv * vec2(aspect(), 1.0);
    vec2 w = vec2(noise(p * 3.0 + t_speed * 0.4), noise(p * 3.0 - t_speed * 0.3)) * 2.0;
    return luma(b / 16.0) * 0.6 + (noise(p * 4.0 + w) + 0.35 * noise(p * 9.0 - w)) * p_ripple * 0.45;
}
vec3 effect(vec2 uv) {
    float m = energy(uv, 1.0) * p_amount; vec3 col = tex(uv); if (m <= 0.0) return col;
    vec2 p = uv * vec2(aspect(), 1.0);
    vec2 q = uv + (vec2(noise(p * 3.0 + t_speed), noise(p * 3.0 + 7.0 - t_speed)) - 0.5) * 0.08 * p_warp;
    float e = 0.008, h = h_(q), hx = h_(q + vec2(e, 0.0)) - h, hy = h_(q + vec2(0.0, e)) - h;
    vec3 n = normalize(vec3(-hx * p_relief / e * 0.22, -hy * p_relief / e * 0.22, 1.0));
    vec3 r = reflect(vec3(0.0, 0.0, -1.0), n);
    float env = 0.5 + 0.5 * sin(r.y * 7.0 + r.x * 3.0 + h * 7.0);
    float metal = pow(env, 2.0) * 0.9 + 0.12 + pow(sat(dot(r, normalize(vec3(-0.5, -0.6, 0.6)))), 18.0) * 1.1;
    vec3 tint = p_color;
    if (p_metal == 3) tint = hsv2rgb(vec3(fract(h * 1.8 + r.x * 0.5), 0.75, 0.9));
    if (p_metal == 4) tint = hsv2rgb(vec3(fract((r.x + r.y) * 0.7 + uv.x * 0.8 + t_speed * 0.15), 0.4, 1.0));
    vec3 o = tint * metal * 1.35 + pow(sat(metal - 0.8), 2.0);
    o = mix(o, o * (0.4 + col * 1.2), p_keep);
    return mix(col, o, sat(m));
}
