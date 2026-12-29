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

float fuel(vec2 uv) {
    vec2 px = vec2(7.0 * u_scale + 1.0) / u_res;
    float a = luma(src(uv + vec2(px.x, 0.0))) - luma(src(uv - vec2(px.x, 0.0))), b = luma(src(uv + vec2(0.0, px.y))) - luma(src(uv - vec2(0.0, px.y)));
    float limit = mix(0.35, 0.015, p_sensitivity);
    float f = smoothstep(limit, limit * 2.0, length(vec2(a, b)));
    f = max(f, smoothstep(0.82, 0.95, luma(src(uv))) * p_bright);
    if (u_has_field == 1) f = energy(uv, 0.0);
    return f;
}
vec3 effect(vec2 uv) {
    float t = t_speed; vec2 p = uv * vec2(aspect(), 1.0);
    float k = p_spread > 0.0 ? sat(u_time / p_spread) : 1.0;
    vec2 wob = (vec2(noise(p * 14.0 + vec2(0.0, t * 5.0)), noise(p * 14.0 + vec2(7.0, t * 5.0))) - 0.5) * 0.006 * p_heat * k;
    vec3 col = src(uv + wob);
    col = mix(col, col * (vec3(0.45, 0.2, 0.14) + p_color * 0.7 * (0.3 + uv.y)), p_tone * k);
    float fire = 0.0;
    float H = 0.15 * p_height;
    float jitter = hash21(uv * u_res);
    for (int i = 0; i < 36; i++) {
        float s = (float(i) + jitter) / 36.0;
        vec2 at = uv + vec2((fbm(p * 9.0 + vec2(float(i) * 0.04, t * 3.5)) - 0.5) * 0.07 * s, s * H);
        if (at.y > 1.0) continue;
        float lit = smoothstep(0.0, 0.25, k * 1.35 - (1.0 - at.y) * 0.5 - hash21(floor(at * vec2(aspect(), 1.0) * 9.0)) * 0.6);
        float n = fbm(p * vec2(22.0, 13.0) + vec2(0.0, t * 9.0) + s * 2.0);
        fire = max(fire, fuel(at) * lit * (1.0 - 0.45 * s) * sat(n * 3.0 - 0.6 - s * 1.1));
    }
    fire = sat(fire * p_amount);
    vec3 flame = mix(p_color * vec3(0.85, 0.35, 0.3), mix(p_color, vec3(1.0, 0.95, 0.6), sat(fire * 2.0 - 1.0)), sat(fire * 1.9));
    col = mix(col, flame, sat(fire * 1.8));
    return screen(col, p_color * fire * 0.4);
}
