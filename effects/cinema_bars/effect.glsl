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
    float k = p_slide > 0.0 ? smoothstep(0.0, 1.0, sat((u_time - p_start) / p_slide)) : step(p_start, u_time);
    vec3 col = src((uv - 0.5) / (1.0 + p_push * k) + 0.5);
    float bar = p_direction == 0 ? max(0.0, 1.0 - aspect() / p_ratio) * 0.5 : max(0.0, 1.0 - p_ratio / aspect() * 0.5) * 0.25;
    if (p_direction == 0 && p_ratio < aspect()) bar = 0.0;
    float e = p_direction == 0 ? min(uv.y, 1.0 - uv.y) : min(uv.x, 1.0 - uv.x);
    return mix(col, p_color, sat((bar * k - e) * (p_direction == 0 ? u_res.y : u_res.x) + 0.5) * step(0.0001, bar * k));
}
