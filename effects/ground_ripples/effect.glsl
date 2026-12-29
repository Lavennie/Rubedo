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
    if (uv.y < p_horizon) return tex(uv);
    float depth = (uv.y - p_horizon) / max(1.0 - p_horizon, 0.01);
    float persp = 1.0 / (depth * 0.9 + 0.12);
    vec2 g = vec2((uv.x - 0.5) * aspect() * persp * 4.2, persp * 3.4) / p_size;
    vec2 bend = vec2(0.0); float ring_light = 0.0, t = t_speed, splash = 0.0;
    for (int layer = 0; layer < 3; layer++) {
        vec2 q = g + vec2(float(layer) * 0.43, float(layer) * 0.71); vec2 base = floor(q);
        for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
            vec2 id = base + vec2(i, j); vec2 h = hash22(id + float(layer) * 23.0);
            float cyc = t * (0.8 + h.x * 0.5) + h.y; float k = fract(cyc), n = floor(cyc);
            if (hash21(id + n * 1.3 + float(layer)) > p_drops * 0.4) continue;
            vec2 c = id + 0.25 + 0.5 * hash22(id + n + 9.0); vec2 d = q - c; float r = length(d);
            float wave = (r - k * 1.15) * 16.0;
            float env = exp(-wave * wave * 0.12) * (1.0 - k) * (1.0 - k);
            float s = sin(wave * 1.6) * env;
            bend += d / max(r, 0.001) * s; ring_light += max(s, 0.0);
            splash += gl(length(d * vec2(1.0, 0.6) + vec2(0.0, k * 2.4 - 0.25)), 0.035) * step(k, 0.12) * (1.0 - k * 6.0);
        }
    }
    vec3 col = tex(uv) * (1.0 - p_wet * 0.6);
    vec2 wob = bend * 0.012 * (0.35 + depth);
    vec2 mirror_ = vec2(uv.x + wob.x, p_horizon - (uv.y - p_horizon) * 0.95 + wob.y * 2.0 + 0.004 * sin(uv.y * 240.0 + u_time * 3.0) * depth);
    float puddle = smoothstep(0.38, 0.55, fbm(vec2((uv.x - 0.5) * aspect() * persp * 1.1, persp * 1.6) + 4.0));
    col = mix(col, src(mirror_) * p_color * 1.1, p_reflect * (0.25 + 0.75 * puddle) * smoothstep(0.0, 0.08, depth));
    col += p_color * ring_light * 0.45 * smoothstep(0.0, 0.1, depth);
    col += splash * p_splash * 0.9;
    return col;
}
