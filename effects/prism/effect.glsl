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
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)); vec3 col = tex(uv) * (1.0 - p_dark * 0.8);
    float k = p_appear > 0.0 ? sat(u_time / p_appear) : 1.0;
    float ai = radians(p_in_angle), ao = radians(p_out_angle), w = 0.006 * p_width;
    vec2 di = vec2(cos(ai), sin(ai));
    float along = dot(d, di), side = dot(d, vec2(-di.y, di.x));
    float travel = mix(2.0, 0.0, sat(k * 2.0));
    float beam = (gl(side, w) + gl(side, w * 4.0) * 0.3) * step(max(travel, 0.0), along);
    col = screen(col, vec3(beam));
    float r = length(d), a = atan(d.y, d.x), da = mod(a - ao + PI, TAU) - PI, half_ = radians(p_spread) * 0.5;
    float x = da / half_ * 0.5 + 0.5, out_ = sat(k * 2.0 - 1.0);
    float fan = smoothstep(-0.12, 0.06, x) * smoothstep(1.12, 0.94, x) * step(r, out_ * 2.5) * smoothstep(p_radius * 0.3, p_radius * 1.1, r);
    vec3 rainbow = hsv2rgb(vec3(sat(x) * 0.8, 0.95, 1.0));
    float shimmer = 0.85 + 0.15 * noise(vec2(x * 14.0, r * 8.0 - u_time * 2.0));
    col = screen(col, rainbow * fan * shimmer * (1.0 - 0.3 * sat(r)) * 0.95);
    if (p_prism_ != 0) {
        float s = poly_sd(d, 3.0, p_radius * 0.5);
        vec3 glass = src(uv + d * 0.12) * 0.55 + 0.1;
        glass += hsv2rgb(vec3(fract(d.x / p_radius * 0.6 + 0.4), 0.7, 1.0)) * 0.16 * sat(k * 2.0 - 0.8);
        glass += gl(s + p_radius * 0.09, p_radius * 0.03) * 0.3;
        col = mix(col, glass, ink(s));
        col = screen(col, vec3(0.85, 0.93, 1.0) * gl(s, 0.0028) * 0.95);
    }
    return col;
}
