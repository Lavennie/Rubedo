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
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c); float r = length(d), t = t_speed;
    vec3 col = tex(uv) * (1.0 - p_dark * 0.65);
    float a = atan(d.y, d.x);
    vec3 light = vec3(0.0);
    for (int layer = 0; layer < 2; layer++) {
        float fl = float(layer), turn = t * (1.0 - fl * 2.0) * 1.3;
        vec2 g = vec2((a + turn) / TAU * (22.0 + fl * 9.0), log(r + 0.08) * (6.0 + fl * 2.0));
        vec2 id = floor(g), f = fract(g) - 0.5; id.x = mod(id.x, 22.0 + fl * 9.0);
        vec2 h = hash22(id + fl * 31.0);
        if (h.x > 0.55) continue;
        float m = gl(length(f * vec2(1.0, 0.8)), 0.2) * (0.6 + 0.4 * sin(t * 9.0 + h.y * 30.0));
        light += mix(p_color, hsv2rgb(vec3(fract(h.y * 3.0 + t * 0.2), 0.75, 1.0)), p_rainbow) * m * smoothstep(p_radius * 1.3, p_radius * 2.4, r);
    }
    col = screen(col * (1.0 + light * p_spots), light * p_spots * 0.75);
    if (p_ball != 0) {
        col = mix(col, vec3(0.3), sat((0.0018 - abs(d.x)) * u_res.y) * step(d.y, -p_radius * 0.9));
        vec2 q = d / p_radius; float rr = length(q);
        if (rr < 1.05) {
            float z = sqrt(max(0.0, 1.0 - rr * rr));
            float lat = asin(clamp(q.y, -1.0, 1.0)), lon = atan(q.x, max(z, 1e-3)) + t * 2.0;
            vec2 g = vec2(lon * 6.5 * max(cos(floor(lat * 8.0 + 0.5) / 8.0), 0.3), lat * 8.0);
            vec2 id = floor(g), f = abs(fract(g) - 0.5); vec2 h = hash22(id);
            vec3 env = src(c + q * p_radius * -2.5 / vec2(aspect(), 1.0) + (h - 0.5) * 0.25);
            vec3 ball = env * 0.55 + vec3(0.16, 0.17, 0.22) + h.x * 0.28 - 0.1;
            ball += pow(sat(sin(h.y * 40.0 + t * 8.0 + q.x * 3.0)), 14.0) * vec3(1.0);
            ball *= (0.45 + 0.65 * z) * (1.0 - 0.45 * step(0.43, max(f.x, f.y)));
            col = mix(col, ball, sat((1.0 - rr) * p_radius * u_res.y + 0.5));
        }
        for (int i = 0; i < 4; i++) {
            float fi = float(i); vec2 h = hash22(vec2(fi, floor(t * 4.0 + fi * 0.27)));
            vec2 e = q - (h - 0.5) * 1.3; float life = sin(fract(t * 4.0 + fi * 0.27) * PI);
            col = screen(col, vec3((gl(e.x, 0.03) * gl(e.y, 0.5) + gl(e.y, 0.03) * gl(e.x, 0.5) + gl(length(e), 0.1)) * life));
        }
    }
    return col;
}
