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
    float t = u_time - p_start; if (t < 0.0) return tex(uv);
    float k = sat(t / p_duration), rise = 1.0 - pow(1.0 - k, 2.2), R = p_radius;
    float shake = exp(-t * 2.0) * 0.016 * p_shake;
    vec2 uvs = uv + vec2(sin(t * 57.0), cos(t * 71.0)) * shake;
    vec2 p = uvs * vec2(aspect(), 1.0), g = vec2(p_center_x * aspect(), p_center_y);
    vec3 col = src(uvs);
    col *= 1.0 + p_color * gl(length(p - g), R * 3.0) * exp(-t * 0.5) * 0.9;
    float hot = exp(-k * 2.2);
    vec2 head = g - vec2(0.0, R * (0.3 + 1.7 * rise));
    float W = R * (0.35 + 0.9 * rise);
    vec2 q = (p - head) / W;
    float roll = t * 1.3;
    float half_ = smoothstep(-0.3, 0.3, q.x), turn = sin(roll * 0.5) * 0.5 + roll * 0.55;
    vec2 ql = rot(turn) * (q + vec2(0.55, 0.0)), qr = rot(-turn) * (q - vec2(0.55, 0.0)) + 4.7;
    float n = mix(fbm(ql * 3.5), fbm(qr * 3.5), half_), n2 = fbm(q * 7.0 + vec2(t * 0.3, t * 0.8));
    float n_lit = mix(fbm(ql * 3.5 + 0.16), fbm(qr * 3.5 + 0.16), half_);
    float cap = 1.0 - length(q * vec2(0.9, 1.45)) + (n - 0.5) * 0.9 + (n2 - 0.5) * 0.35;
    float x = (p.x - g.x) / (R * (0.16 + 0.22 * pow(sat((p.y - head.y) / max(g.y - head.y, 0.01)), 3.0)));
    float sn = fbm(vec2(x * 2.0, p.y * 14.0 + t * 3.5));
    float stem = (1.0 - abs(x) + (sn - 0.5) * 1.1) * step(head.y, p.y) * step(p.y, g.y + 0.02);
    vec2 b = (p - g) / vec2(R * (0.8 + rise), R * 0.3);
    float base = 1.0 - length(b) + (fbm(b * 3.0 - vec2(t, 0.0)) - 0.5) * 1.1;
    float body = max(max(cap, stem * 0.8), base * step(p.y, g.y + R * 0.12));
    if (body > -0.1) {
        float heat = sat((n2 - 0.35) * 1.8 + 0.5) * hot + sat(0.75 - length(q * vec2(0.8, 1.6) - vec2(0.0, 0.45))) * (0.4 + hot);
        float lit = 0.8 + (n_lit - n) * 2.2 + 0.2 * sat(-q.y);
        vec3 smoke = p_color2 * lit * (0.8 + 0.5 * n2);
        vec3 c = mix(smoke, mix(p_color, vec3(1.0, 0.95, 0.65), sat(heat * 1.4 - 0.5)) * (0.9 + 0.5 * n), sat(heat * 1.25));
        col = mix(col, c, smoothstep(-0.02, 0.22, body) * p_smoke_);
    }
    vec2 e = (p - g) / vec2(1.0, 0.3); float r = length(e), front = t * 0.9;
    col = screen(col, vec3(1.0, 0.85, 0.65) * gl(r - front, 0.015 + front * 0.03) * exp(-t * 1.2) * p_ring);
    return col + vec3(1.0, 0.95, 0.85) * exp(-t * 4.5) * p_flash * 1.3;
}
