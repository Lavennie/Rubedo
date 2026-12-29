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
    float beat = 0.0;
    if (p_bpm > 0.0) { float k = fract(u_time * p_bpm / 60.0); beat = exp(-k * 14.0) + 0.6 * exp(-abs(k - 0.28) * 22.0); }
    float live = p_fade > 0.0 ? 1.0 - sat(u_time / p_fade) : 1.0, A = p_amount * live;
    vec2 d = uv - 0.5; float r = length(d * vec2(1.15, 1.25));
    vec3 col = tex(uv);
    float blur = p_blur * A * sat(r * 1.6) * (0.6 + beat) * 0.02;
    if (blur > 0.0005) { vec3 acc = vec3(0.0); for (int i = 0; i < 10; i++) acc += src(uv - d * blur * float(i) * 0.6); col = acc / 10.0; }
    vec2 p = uv * vec2(aspect(), 1.0);
    float n = fbm(p * 4.0), edge = smoothstep(0.75 - A * 0.45, 0.95 - A * 0.2, r + (n - 0.5) * 0.45);
    col = mix(col, col * p_color * 1.4, sat(edge * (0.8 + beat * 0.4)));
    col = mix(col, p_color * 0.5, sat(edge * edge * 0.8 * A));
    float spl = smoothstep(0.62, 0.66, fbm(p * 9.0 + 31.0) + fbm(p * 27.0) * 0.25 - 0.12) * smoothstep(0.55, 0.8, r + (1.0 - p_splatter) * 0.4);
    col = mix(col, p_color * (0.55 + 0.4 * fbm(p * 30.0)), spl * step(0.001, p_splatter) * sat(A * 1.6));
    float warp = fbm(p * 5.0) * 2.0;
    vec3 v = voronoi(p * 9.0 + vec2(warp, fbm(p * 5.0 + 4.0) * 2.0), 0.0);
    float vein = smoothstep(0.09, 0.0, v.y - v.x) * smoothstep(0.45, 0.8, r + (beat - 0.5) * 0.06);
    col = mix(col, p_color * 0.25, vein * p_veins * A);
    col = mix(col, vec3(luma(col)) * vec3(1.05, 0.9, 0.9), A * 0.35 * (1.0 - edge));
    return col * (1.0 - beat * 0.08 * A);
}
