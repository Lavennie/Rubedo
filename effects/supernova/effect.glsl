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
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c); float r = length(d), a = atan(d.y, d.x);
    float t = u_time - p_start;
    vec3 col = tex(uv);
    if (t < 0.0) {
        float k = p_charge > 0.0 ? sat(1.0 + t / p_charge) : 0.0; if (k <= 0.0) return col;
        col *= 1.0 - p_dark * k * 0.75;
        float inflow = smoothstep(0.55, 0.8, afbm(a, 14.0, r * 9.0 + u_time * 4.0)) * gl(r - 0.3 * (1.2 - k), 0.14) * k;
        col = screen(col, p_color * inflow * 1.3);
        return screen(col, p_color2 * gl(r, 0.012 + 0.03 * k * k) * k * 1.5 + p_color * gl(r, 0.09 * k) * k);
    }
    float k = sat(t / p_duration), fade = pow(1.0 - k, 1.4), grow = 1.0 - pow(1.0 - k, 3.0);
    if (k >= 1.0) return col;
    vec2 off = d / max(r, 1e-4) * gl(r - p_radius * grow, 0.05) * 0.03 * fade / vec2(aspect(), 1.0);
    col = src(uv - off) * (1.0 - p_dark * 0.6 * fade);
    float n = afbm(a, 5.0, r * 6.0 - t * 2.0), n2 = afbm(a, 11.0, r * 11.0 - t * 3.5);
    float shell = gl(r - p_radius * grow * (0.8 + 0.4 * n), 0.03 + 0.09 * k) * (0.35 + 1.5 * n2);
    float fill = sat(1.0 - r / max(p_radius * grow, 1e-3)) * (0.3 + 1.2 * n2);
    float ray = pow(sat(anoise(a, 17.0, t * 0.6) * 1.55 - 0.45), 3.0) * gl(r, p_radius * (0.35 + grow)) * p_rays * 3.0;
    vec3 light = p_color * (shell * 1.3 + fill * 0.7) + p_color2 * (gl(r, 0.04 + 0.1 * fade) * 1.6 + ray + shell * shell * 0.5);
    col = screen(col, sat(light * fade));
    return col + exp(-t * 3.5) * p_flash;
}
