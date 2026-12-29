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
    vec2 A = vec2(p_x1 * aspect(), p_y1), B = vec2(p_x2 * aspect(), p_y2), p = uv * vec2(aspect(), 1.0);
    vec3 col = tex(uv), light = vec3(0.0); float t = t_speed;
    for (int s = 0; s < p_strings; s++) {
        vec2 off = vec2(0.0, float(s) * 0.11);
        float sag = p_sag * (1.0 - 0.25 * float(s % 2));
        float wire = 1e3; vec2 prev = A + off;
        for (int i = 1; i <= 24; i++) { float k = float(i) / 24.0; vec2 q = mix(A, B, k) + off + vec2(0.0, sag * 4.0 * k * (1.0 - k)); wire = min(wire, seg(p, prev, q)); prev = q; }
        col = mix(col, vec3(0.05, 0.08, 0.05), sat((0.0016 - wire) * u_res.y + 0.4));
        for (int i = 0; i < p_bulbs; i++) {
            float f = float(i), k = (f + 0.5 + (s % 2 == 0 ? 0.0 : 0.3)) / float(p_bulbs);
            vec2 at = mix(A, B, k) + off + vec2(0.0, sag * 4.0 * k * (1.0 - k) + 0.014 * p_size);
            vec2 e = p - at; if (dot(e, e) > 0.04 * p_size * p_size) continue;
            vec3 c = p_colors == 0 ? vec3(1.0, 0.82, 0.45) : p_colors == 1 ? (i % 3 == 0 ? vec3(1.0, 0.15, 0.1) : i % 3 == 1 ? vec3(0.15, 1.0, 0.25) : vec3(1.0, 0.75, 0.1))
                   : p_colors == 2 ? hsv2rgb(vec3(fract(f / 7.0 + float(s) * 0.2), 0.8, 1.0)) : p_color;
            float on = p_blink == 0 ? 0.65 + 0.35 * sin(t * 3.0 + f * 2.4 + float(s) * 4.0) : p_blink == 1 ? 0.2 + 0.8 * pow(0.5 + 0.5 * sin(t * 8.0 - f * 0.9), 4.0)
                     : p_blink == 2 ? 0.2 + 0.8 * step(0.0, sin(t * 4.0 + mod(f, 2.0) * PI)) : 1.0;
            float body = length(e * vec2(1.45, 1.0)) - 0.0115 * p_size;
            light += c * (gl(length(e), 0.02 * p_size) * 0.8 + gl(length(e), 0.065 * p_size) * 0.25) * on * p_glow_amount;
            col = mix(col, mix(c * (0.35 + 0.65 * on), vec3(1.0), gl(length(e - vec2(-0.002, -0.003) * p_size), 0.004 * p_size) * on), sat(0.5 - body * u_res.y));
        }
    }
    return screen(col, sat(light));
}
