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
    vec3 col = tex(uv); vec2 p = uv * vec2(aspect(), 1.0);
    float k = p_build > 0.0 ? sat(u_time / p_build) : 1.0;
    float th = 0.026 * p_depth * k * (0.5 + 1.0 * noise(vec2(p.x * 28.0, floor(uv.y * 9.0))) + 0.4 * noise(vec2(p.x * 90.0, 1.0)));
    float snow = 0.0, limit = mix(0.5, 0.07, p_sensitivity);
    for (int i = 0; i < 12; i++) {
        float dy = (float(i) + 0.5) / 12.0 * th;
        if (dy > uv.y) break;
        float a = 0.0;
        vec3 below = src(uv - vec2(0.0, dy - th / 12.0)), above = src(uv - vec2(0.0, dy + th / 12.0 + 2.0 * u_scale / u_res.y));
        a = smoothstep(limit, limit * 1.8, length(below - above));
        snow = max(snow, a * (1.0 - 0.3 * float(i) / 12.0));
    }
    vec3 outc = mix(col, mix(vec3(luma(col)), col, 0.55) * vec3(0.86, 0.93, 1.08) + 0.04, p_cold * k);
    float n = fbm(p * 5.0);
    float gnd = smoothstep(1.0 - p_ground * k * 0.5 - 0.06, 1.0 - p_ground * k * 0.5 + 0.06, uv.y + (n - 0.5) * 0.18) * step(0.001, p_ground);
    float shade = 0.86 + 0.18 * fbm(p * 14.0 + 3.0);
    outc = mix(outc, p_color * shade, sat(snow * 1.4) * step(0.001, th));
    outc = mix(outc, p_color * (shade - 0.1 * sat(uv.y * 2.0 - 1.4)) * (0.86 + 0.2 * luma(col)), gnd * 0.95);
    float tw = step(0.992, hash21(floor(p * 190.0))) * (0.5 + 0.5 * sin(u_time * 5.0 + hash21(floor(p * 190.0) + 1.0) * 30.0));
    outc += tw * p_sparkle * max(gnd, snow);
    for (int layer = 0; layer < 3; layer++) {
        float fl = float(layer), sc = 11.0 + fl * 9.0;
        vec2 q = p * sc; q.y -= u_time * (1.6 - fl * 0.3); q.x += sin(u_time * 0.9 + q.y * 0.6 + fl * 2.0) * 0.4;
        vec2 id = floor(q), h = hash22(id + fl * 7.0);
        if (hash21(id + fl * 31.0) > p_flakes * 0.25) continue;
        outc = mix(outc, vec3(1.0), gl(length(fract(q) - 0.25 - 0.5 * h), 0.09 - fl * 0.012) * (0.95 - fl * 0.2));
    }
    return outc;
}
