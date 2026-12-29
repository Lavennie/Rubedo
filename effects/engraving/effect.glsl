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

float lines(vec2 px, float dark, float a, float sp) {
    vec2 q = rot(a) * px;
    float y = q.y + sin(q.x / (sp * 3.5) + t_speed * 3.0) * sp * 0.6 * p_wave + (noise(q / (sp * 12.0)) - 0.5) * sp * 3.0 * p_wave;
    float f = abs(fract(y / sp) - 0.5) * 2.0;
    return sat((dark - f) * sp * 0.5 + 0.5);
}
vec3 effect(vec2 uv) {
    float sp = p_spacing * u_scale * 1.3; sp = max(sp, 2.5);
    vec2 px = uv * u_res; float a = radians(p_angle);
    vec3 c = tex(uv); float l = luma(c);
    vec3 paper = p_color2 + (fbm(px / (3.0 * max(u_scale, 0.4))) - 0.5) * 0.14 * p_paper_;
    vec2 e = vec2(2.0 * u_scale) / u_res;
    float edge = abs(luma(src(uv + vec2(e.x, 0.0))) - luma(src(uv - vec2(e.x, 0.0)))) + abs(luma(src(uv + vec2(0.0, e.y))) - luma(src(uv - vec2(0.0, e.y))));
    if (p_style == 2) {
        vec2 off = vec2(5.0, -3.0) * u_scale * p_misprint * 1.5 / u_res;
        vec3 c2 = src(uv + off);
        float one = sat((1.0 - luma(c)) * 1.15), two = sat(c2.r - c2.b * 0.6 - c2.g * 0.2 + 0.15);
        float g1 = noise(px / (1.6 * max(u_scale, 0.5))), g2 = noise(px / (1.6 * max(u_scale, 0.5)) + 31.0);
        vec3 o = paper;
        o *= mix(vec3(1.0), p_color, sat((one - g1 * 0.45) * 1.7));
        o *= mix(vec3(1.0), vec3(1.0, 0.35, 0.45), sat((two - g2 * 0.45) * 1.9));
        return o;
    }
    float dark = pow(sat(1.0 - l), 1.1);
    float ink_ = lines(px, dark, -a, sp);
    ink_ = max(ink_, lines(px, sat(dark * 2.0 - 1.15), -a + 1.2, sp));
    ink_ = max(ink_, sat(edge * 3.0 - 0.35));
    vec3 ink_color = p_style == 1 ? sat(c * 0.75 + (c - l) * 0.5) : p_color;
    vec3 o = paper;
    if (p_style == 1) o = mix(paper, paper * (0.55 + c * 0.6), 0.8);
    return mix(o, ink_color, ink_);
}
