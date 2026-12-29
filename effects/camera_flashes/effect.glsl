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
    vec3 col = tex(uv), light = vec3(0.0); float whole = 0.0;
    vec2 p = uv * vec2(aspect(), 1.0);
    for (int i = 0; i < 14; i++) {
        if (p_rate <= 0.0) break;
        float f = float(i), period = 14.0 / p_rate, t = u_time + f * period / 14.0 + hash11(f) * 0.13;
        float n = floor(t / period), age = t - n * period;
        if (age > 0.4) continue;
        vec2 h = hash22(vec2(f, n)); float x = h.x;
        if (p_sides != 0) x = x < 0.5 ? x * 0.55 : 1.0 - (1.0 - x) * 0.55;
        vec2 c = vec2(x * aspect(), p_area_y + (h.y - 0.5) * p_spread);
        float e = exp(-age * 16.0), s = p_size * (0.5 + hash11(f + n * 3.0));
        vec2 d = p - c; float r = length(d);
        light += p_color * (gl(r, 0.026 * s) * 1.8 + gl(r, 0.13 * s) * 0.55 + gl(d.y, 0.0022) * gl(d.x, 0.19 * s) * 0.9 + gl(d.x, 0.0022) * gl(d.y, 0.09 * s) * 0.6) * e;
        whole = max(whole, e * step(0.7, hash11(f * 7.0 + n)));
    }
    col = screen(col, sat(light * p_intensity));
    return col + whole * p_white * 0.6;
}
