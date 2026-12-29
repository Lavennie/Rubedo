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

float drops(vec2 p, float t) {
    float f = 0.0;
    for (int i = 0; i < 90; i++) {
        if (float(i) >= 46.0 * p_amount) break;
        float n = float(i); vec2 h = hash22(vec2(n, 3.0)); float h2 = hash11(n + 9.0);
        float ang = -PI * 0.5 + (h.x - 0.5) * 2.4;
        vec2 v = vec2(cos(ang) * 1.1, sin(ang) * (0.7 + 0.9 * h.y) * p_height) * p_radius * 4.2;
        float tt = t * (0.85 + 0.3 * h2);
        vec2 at = v * tt + vec2(0.0, 2.3 * p_gravity * p_radius * 4.0 * tt * tt * 0.5);
        vec2 vel = v + vec2(0.0, 2.3 * p_gravity * p_radius * 4.0 * tt);
        float s = p_radius * (0.022 + 0.085 * h2 * h2 * h2) * sat(1.35 - t);
        vec2 dir = normalize(vel + 1e-4), e = p - at;
        float along = dot(e, dir), across = dot(e, vec2(-dir.y, dir.x));
        float len = 1.0 + sat(length(vel) * 0.9) * 1.6;
        f += s * s / (along * along / (len * len) + across * across + 1e-6);
    }
    float up = sin(sat(t / 0.75) * PI) * p_radius * p_height;
    for (int i = 0; i < 11; i++) {
        float n = float(i), x = (n - 5.0) / 5.0; float h = up * (0.5 + 0.6 * hash11(n + 30.0)) * (1.0 - 0.3 * x * x);
        vec2 base = vec2(x * p_radius * (0.35 + t * 0.55), 0.0), tip = base + vec2(x * h * 0.55, -h);
        float w = p_radius * 0.07 * p_amount * sat(1.1 - t);
        float sd = seg(p, base, tip);
        f += w * w * 0.7 / (sd * sd + 1e-6) + pow(w * 1.2, 2.0) / (dot(p - tip, p - tip) + 1e-6);
    }
    float pool = p_radius * (0.25 + 0.65 * sat(t * 1.8)) * sat(1.3 - t);
    vec2 q = p / vec2(pool + 1e-4, pool * 0.16 + 1e-4);
    f += 1.3 * exp(-dot(q, q));
    return f;
}
vec3 effect(vec2 uv) {
    float k = moment(p_duration, p_every); vec3 col = tex(uv); if (k >= 1.0) return col;
    float t = k * 1.15; vec2 p = rel(uv, vec2(p_center_x, p_center_y));
    float f = drops(p, t); if (f < 0.55) return col;
    float e = 0.004, fx = drops(p + vec2(e, 0.0), t) - f, fy = drops(p + vec2(0.0, e), t) - f;
    float a = smoothstep(0.85, 1.1, f);
    float edge = sat(1.0 - (f - 1.0) * 0.45);
    vec3 n = normalize(vec3(-vec2(fx, fy) / (f * f + 0.3) * 0.9, 0.55));
    float spec = pow(sat(dot(n, normalize(vec3(-0.45, -0.6, 0.66)))), 14.0);
    vec3 body;
    if (p_liquid == 0) body = mix(src(uv + n.xy * 0.035) * 1.05, p_color, 0.25 + 0.5 * edge) + spec * 0.9 + edge * 0.12;
    else if (p_liquid == 5) body = mix(p_color, vec3(1.0, 0.92, 0.4), sat((f - 1.4) * 0.35)) * (0.8 + 0.4 * noise(p * 60.0 - u_time * 3.0)) * (1.0 - 0.4 * edge);
    else body = p_color * (0.68 + 0.42 * sat(dot(n, vec3(-0.45, -0.6, 0.66)))) + spec * (p_liquid == 2 ? 0.15 : 0.65);
    if (p_liquid == 5) col = screen(col, p_color * sat(f - 0.55) * 0.35);
    return mix(col, body, a * sat((1.0 - k) * 5.0));
}
