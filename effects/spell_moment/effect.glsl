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
    vec2 p = rel(uv, vec2(p_center_x, p_center_y)) / p_radius; float k = moment(p_duration, p_every);
    if (k >= 1.0) return tex(uv);
    float env = smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.75, 1.0, k)), down = p_style == 3 ? -1.0 : 1.0;
    vec3 light = vec3(0.0);
    for (int i = 0; i < 3; i++) {                       // rings sweeping over the spot
        float kk = sat(k * 1.6 - float(i) * 0.18); float y = mix(1.0, -1.3, down > 0.0 ? kk : 1.0 - kk);
        vec2 q = vec2(p.x, (p.y - y) * 3.6); float d = abs(length(q) - 1.0);
        light += p_color * (gl(d, 0.06) + gl(d, 0.3) * 0.35) * sin(kk * PI);
    }
    light += p_color * gl(p.x, 0.75) * smoothstep(1.1, 0.6, p.y) * smoothstep(-2.6, -0.2, p.y) * 0.35;       // pillar
    for (int i = 0; i < 28; i++) {
        float f = float(i); vec2 h = hash22(vec2(f, 2.0)); float life = fract(h.y + k * (1.1 + hash11(f)));
        vec2 q = p - vec2((h.x - 0.5) * 2.1, (1.1 - life * 2.6) * down - (down < 0.0 ? 0.6 : 0.0));
        float s = 0.09 * (0.6 + hash11(f + 9.0));
        if (dot(q, q) > s * s * 6.0) continue;
        float d;
        if (p_style == 0) d = min(max(abs(q.x) - s, abs(q.y) - s * 0.32), max(abs(q.y) - s, abs(q.x) - s * 0.32));
        else if (p_style == 1) d = max(abs(q.x) * 1.1 + q.y - s, -(abs(q.x) * 1.1 + q.y - s * 0.2));
        else if (p_style == 2) d = seg(q, vec2(0.0, -s * 1.6), vec2(0.0, s)) - s * 0.12;
        else if (p_style == 3) d = abs(length(q) - s * 0.8) - s * 0.16 + step(q.y, -s * 0.2) * 0.0;
        else if (p_style == 4) { vec2 z = q / s; d = (min(min(seg(z, vec2(-0.7, -0.7), vec2(0.7, -0.7)), seg(z, vec2(0.7, -0.7), vec2(-0.7, 0.7))), seg(z, vec2(-0.7, 0.7), vec2(0.7, 0.7))) - 0.18) * s; }
        else d = sd_heart(q / s) * s;
        float fade = sin(life * PI);
        light += (p_color2 * sat(0.5 - d * p_radius * u_res.y) + p_color * gl(max(d, 0.0), s * 0.7) * 0.6) * fade;
    }
    vec3 col = tex(uv);
    float near = gl(length(p * vec2(1.0, 0.7)), 1.1) * env;
    if (p_style == 3) col = mix(col, vec3(luma(col)) * p_color * 0.9, sat(near * p_intensity));
    col = mix(col, col * (0.6 + p_color * 0.9), near * 0.35 * p_intensity);
    return screen(col, light * env * p_intensity);
}
