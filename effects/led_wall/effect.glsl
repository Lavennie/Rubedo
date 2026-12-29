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
    float cell = u_res.x / float(p_across); vec2 px = uv * u_res, id = floor(px / cell), f = fract(px / cell) - 0.5;
    vec3 c = tex((id + 0.5) * cell / u_res);
    float wave = 0.5 + 0.5 * sin((id.x + id.y) * 0.18 - t_speed * 4.0);
    c = mix(c, c * hsv2rgb(vec3(fract(id.x / float(p_across) - t_speed * 0.25), 0.8, 1.0)) * 1.7, p_wave * (0.6 + 0.4 * wave));
    if (hash21(id + 7.0) < p_dead * 0.3) c *= step(0.85, hash11(floor(t_speed * 9.0) + hash21(id) * 50.0));
    float half_ = 0.5 * (1.0 - p_gap), aa = 0.8 / cell;
    float d = p_shape == 0 ? length(f) - half_ : p_shape == 3 ? abs(f.x) + abs(f.y) - half_ * 1.3 : max(abs(f.x), abs(f.y)) - half_;
    float a = sat(0.5 - d / max(aa * 2.0, 0.01));
    vec3 o = c * a * p_boost;
    if (p_shape == 2) { float k = floor((f.x + 0.5) * 3.0); vec3 mask = k < 0.5 ? vec3(1.0, 0.12, 0.12) : k < 1.5 ? vec3(0.12, 1.0, 0.12) : vec3(0.12, 0.12, 1.0);
        o = c * mask * a * p_boost * 1.9 * sat(abs(fract((f.x + 0.5) * 3.0) - 0.5) * -6.0 + 2.6); }
    o += c * gl(length(f), 0.55) * 0.3 * p_glow_amount;
    o *= 1.0 - p_refresh * (0.5 + 0.5 * sin(uv.y * 26.0 - t_speed * 17.0)) * 0.5;
    return o;
}
