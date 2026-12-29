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
    vec2 p = uv * vec2(aspect(), 1.0), d = rel(uv, vec2(p_center_x, p_center_y));
    float edge = smoothstep(p_radius * 0.7, p_radius * 1.8, length(d * vec2(0.8, 1.0)));
    vec3 col = tex(uv);
    float n = fbm(p * 3.0 + u_time * 0.05 * p_speed);
    col = mix(col, mix(p_color, p_color2, smoothstep(0.3, 0.7, n)), edge * p_wash * (0.55 + 0.45 * n));
    vec2 g = rot(0.7854) * p * 46.0; float dots = smoothstep(0.34, 0.24, length(fract(g) - 0.5));
    col = mix(col, vec3(1.0), dots * p_tone * edge * smoothstep(0.45, 0.75, fbm(p * 2.2 + 7.0)) * 0.8);
    for (int i = 0; i < 46; i++) {
        float f = float(i); vec2 h = hash22(vec2(f, 1.0));
        vec2 c = vec2(h.x * aspect(), fract(h.y - u_time * 0.012 * p_speed * (1.0 + hash11(f))));
        vec2 rc = c - vec2(p_center_x * aspect(), p_center_y);
        float away = smoothstep(p_radius * 0.6, p_radius * 1.2, length(rc * vec2(0.8, 1.0)));
        if (i < 22) {
            float s = (0.015 + 0.065 * hash11(f + 4.0) * hash11(f + 4.0)), r = length(p - c) / s;
            float disc = sat((1.0 - r) * s * u_res.y), ring = smoothstep(0.65, 1.0, r) * disc;
            col = screen(col, mix(p_color2, vec3(1.0), 0.4) * (disc * 0.22 + ring * 0.4) * p_bubbles * away);
        } else {
            float tw = pow(0.5 + 0.5 * sin(u_time * p_speed * 3.0 + f * 2.7), 2.0);
            float s = (0.014 + 0.05 * hash11(f + 8.0) * hash11(f + 2.0)) * (0.5 + 0.5 * tw);
            vec2 q = p - c;
            float star = gl(q.x, s * 0.09) * gl(q.y, s * 0.9) + gl(q.y, s * 0.09) * gl(q.x, s * 0.9) + gl(length(q), s * 0.22) * 1.2 + gl(length(q), s * 0.8) * 0.25;
            col = screen(col, vec3(1.0, 0.98, 0.96) * sat(star) * p_sparkles * away);
        }
    }
    return col;
}
