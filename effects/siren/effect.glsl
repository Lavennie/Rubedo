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
    float t = t_speed; vec3 col = tex(uv) * (1.0 - p_dark * 0.7);
    float ph = fract(t), left = step(ph, 0.5);
    float strobe = mix(1.0, step(0.35, fract(t * 8.0)), p_strobe);
    float a = left * strobe, b = (1.0 - left) * strobe;
    if (p_kind == 3) { a = b = 0.5 + 0.5 * sin(t * TAU); }
    if (p_kind == 2) { float s = sin(t * TAU * 1.5); a = pow(sat(s), 2.0); b = pow(sat(-s), 2.0); }
    vec2 pa = rel(uv, vec2(-0.02, 0.45)), pb = rel(uv, vec2(1.02, 0.45));
    float la = exp(-dot(pa, pa) / (p_reach * p_reach)) * a, lb = exp(-dot(pb, pb) / (p_reach * p_reach)) * b;
    vec3 light = (p_color * la + p_color2 * lb) * p_intensity;
    col *= 1.0 + light * 1.6;
    col = screen(col, light * 0.6);
    col = screen(col, (p_color * a * gl(length(pa), 0.07) + p_color2 * b * gl(length(pb), 0.07)) * p_intensity * 1.4);
    float streak = gl(uv.y - 0.45, 0.004);
    col = screen(col, (p_color * a * exp(-uv.x * 4.0) + p_color2 * b * exp(-(1.0 - uv.x) * 4.0)) * streak * p_intensity);
    return col;
}
