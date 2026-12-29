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

vec2 star(vec2 id, out float w) {
    vec2 h = hash22(id); vec2 s = id + 0.5 + (h - 0.5) * 0.7 + 0.14 * vec2(sin(t_speed * 2.0 + h.x * 30.0), cos(t_speed * 2.0 + h.y * 30.0));
    float cell = 0.085 * p_size; vec2 uv = s * cell / vec2(aspect(), 1.0);
    w = mix(0.75, smoothstep(0.1, 0.75, luma(src(uv))), p_follow);
    return s;
}
vec3 effect(vec2 uv) {
    float cell = 0.085 * p_size; vec2 p = uv * vec2(aspect(), 1.0) / cell, base = floor(p);
    vec3 col = tex(uv);
    col = mix(col, col * vec3(0.16, 0.2, 0.42) + vec3(0.01, 0.015, 0.05), p_night);
    float line = 0.0, glow_ = 0.0, core = 0.0;
    vec2 S_[25]; float W_[25];
    for (int j = 0; j < 5; j++) for (int i = 0; i < 5; i++) { float w; S_[j * 5 + i] = star(base + vec2(i - 2, j - 2), w); W_[j * 5 + i] = w; }
    float px = cell * u_res.y;
    for (int j = 1; j < 4; j++) for (int i = 1; i < 4; i++) {
        int a = j * 5 + i; vec2 id = base + vec2(i - 2, j - 2);
        float born = p_build > 0.0 ? sat((u_time / p_build - hash21(id) * 0.8) * 4.0) : 1.0;
        vec2 d = p - S_[a]; float big = W_[a] * (0.5 + hash21(id + 4.0));
        float tw = 1.0 - 0.45 * p_twinkle * sin(u_time * (2.0 + 3.0 * hash21(id + 1.0)) + hash21(id) * 40.0);
        core += gl(length(d) * px, 1.0 + 3.0 * big * max(u_scale, 0.4)) * sat(big * 2.0) * born * tw;
        glow_ += gl(length(d), 0.18) * big * born * tw * 0.5 + (gl(d.x * px, 1.2) * gl(d.y, 0.3) + gl(d.y * px, 1.2) * gl(d.x, 0.3)) * step(1.0, big) * tw * born;
    }
    for (int j = 0; j < 4; j++) for (int i = 0; i < 4; i++) {
        int a = j * 5 + i; vec2 id = base + vec2(i - 2, j - 2);
        for (int k = 0; k < 3; k++) {
            ivec2 o = k == 0 ? ivec2(1, 0) : k == 1 ? ivec2(0, 1) : ivec2(1, 1);
            if (hash21(id * 3.0 + float(k) * 11.0) > p_links * 0.75) continue;
            int b = (j + o.y) * 5 + i + o.x;
            float born = p_build > 0.0 ? sat((u_time / p_build - hash21(id + float(k)) * 0.7 - 0.2) * 3.0) : 1.0;
            vec2 A = S_[a], B = mix(A, S_[b], born);
            line = max(line, sat(1.3 - seg(p, A, B) * px / max(u_scale * 1.3, 0.6)) * min(W_[a], W_[b]) * step(0.001, born));
        }
    }
    col = screen(col, p_color * line * 0.8);
    col = screen(col, p_color2 * sat(glow_));
    return mix(col, mix(p_color2, vec3(1.0), 0.4), sat(core));
}
