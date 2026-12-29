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

float h_(vec2 uv) {
    vec3 b = src(uv) * 2.0; vec2 px = vec2(3.5 * u_scale) / u_res;
    b += src(uv + px) + src(uv - px) + src(uv + vec2(px.x, -px.y)) + src(uv + vec2(-px.x, px.y));
    return luma(b / 6.0);
}
vec3 effect(vec2 uv) {
    float a = t_speed * TAU;
    vec2 L = vec2(p_center_x, p_center_y) + vec2(cos(a) / aspect(), sin(a)) * p_orbit;
    float e = 3.0 * u_scale / u_res.y;
    vec2 ee = vec2(e / aspect(), e);
    float h = h_(uv), hx = h_(uv + vec2(ee.x, 0.0)) - h_(uv - vec2(ee.x, 0.0)), hy = h_(uv + vec2(0.0, ee.y)) - h_(uv - vec2(0.0, ee.y));
    vec3 n = normalize(vec3(-hx * p_relief * 2.0, -hy * p_relief * 2.0, 1.0));
    vec3 pos = vec3(rel(uv, L), h * 0.04 * p_relief), to_ = vec3(0.0, 0.0, p_height) - pos;
    vec3 l = normalize(to_);
    float fall = exp(-dot(pos.xy, pos.xy) / (p_radius * p_radius));
    float diff = sat(dot(n, l)), spec = pow(sat(dot(n, normalize(l + vec3(0.0, 0.0, 1.0)))), 40.0);
    vec3 col = tex(uv);
    vec3 o = col * (p_ambient + p_color * diff * fall * p_intensity) + p_color * spec * fall * p_shine * 0.8;
    o = mix(col, o, energy(uv, 1.0));
    if (p_bulb != 0) { float r = length(rel(uv, L)); o = screen(o, p_color * (gl(r, 0.035) * 0.7 + gl(r, 0.1) * 0.25) + vec3(gl(r, 0.012))); }
    return o;
}
