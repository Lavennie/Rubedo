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
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)); float t = t_speed, a = radians(p_angle);
    vec2 q = rot(-a) * d; q.x += q.y * 0.35; q /= p_size; float s = 0.008 + p_soft * 0.07, m = 0.0; vec3 tint = p_color;
    if (p_gobo == 0) { vec2 h = vec2(0.42, 0.34); float box = max(abs(q.x) - h.x, abs(q.y) - h.y);
        m = smoothstep(s, -s, box) * smoothstep(0.02 - s, 0.02 + s, abs(q.x)) * smoothstep(0.018 - s, 0.018 + s, abs(q.y + 0.04)); }
    else if (p_gobo == 1) { float f = abs(fract(q.y * 11.0 + sin(t) * 0.05) - 0.5) * 2.0; m = smoothstep(0.55 - s * 8.0, 0.55 + s * 8.0, f) * smoothstep(0.75, 0.55, abs(q.x)) * smoothstep(0.6, 0.42, abs(q.y)); }
    else if (p_gobo == 2) { vec2 sway = vec2(sin(t * 2.0 + q.y * 3.0), cos(t * 1.6 + q.x * 4.0)) * 0.035;
        vec3 v = voronoi((q + sway) * 9.0, t * 0.7); vec3 v2 = voronoi((q - sway) * 16.0 + 5.0, t);
        float leaves = fbm((q + sway) * 4.0);
        m = smoothstep(0.62 + s * 3.0, 0.2 - s, v.x + (leaves - 0.5) * 1.1) * 0.85 + smoothstep(0.55, 0.25, v2.x + leaves - 0.5) * 0.45; m = sat(m); }
    else if (p_gobo == 3) { float f = abs(fract(q.x * 6.0) - 0.5) / 6.0; m = smoothstep(0.022 - s * 0.5, 0.022 + s * 0.5, f) * smoothstep(s, -s, max(abs(q.x) - 0.45, abs(q.y) - 0.36)) * smoothstep(0.012 - s, 0.012 + s, abs(q.y + 0.17)); }
    else if (p_gobo == 4) { float r = length(q), an = atan(q.y, q.x); float k = 12.0; float sp = abs(fract(an / TAU * k) - 0.5) * TAU / k * r;
        float lead = min(min(abs(r - 0.14), abs(r - 0.3)), r > 0.14 ? (0.5 - fract(an / TAU * k) == 0.0 ? 0.0 : abs(fract(an / TAU * k + 0.5) - 0.5) * TAU / k * r) : 1.0);
        m = smoothstep(0.43 + s, 0.43 - s, r) * smoothstep(0.008 - s * 0.3, 0.008 + s * 0.3, lead);
        float ring = r < 0.14 ? 0.0 : r < 0.3 ? 1.0 : 2.0; tint = mix(p_color, hsv2rgb(vec3(fract(hash11(floor(an / TAU * k) + ring * 20.0) + t * 0.02), 0.8, 1.0)), 0.8); }
    else if (p_gobo == 5) { vec2 w = q + vec2(sin(q.y * 7.0 + t * 1.5) * 0.04, 0.0); vec2 g = w * 16.0; g.x += 0.5 * mod(floor(g.y), 2.0); vec2 f = fract(g) - 0.5;
        float r = length(f), flower = 0.3 + 0.12 * cos(atan(f.y, f.x) * 6.0);
        m = 0.3 + 0.7 * max(smoothstep(flower + s * 4.0, flower - s * 4.0, r) * step(0.09, r), 0.0); m *= smoothstep(0.62, 0.4, abs(w.x)) * smoothstep(0.55, 0.35, abs(w.y)); }
    else { vec2 w = q * 9.0 + vec2(noise(q * 5.0 + t), noise(q * 5.0 - t)) * 1.6; vec3 v = voronoi(w, t * 2.0);
        m = (0.18 + pow(sat(1.0 - (v.y - v.x) * 1.5), 3.0)) * smoothstep(0.45, 0.25, length(q)); }
    vec3 col = tex(uv);
    vec3 dark = col * (1.0 - p_shadow * 0.7) * mix(vec3(1.0), vec3(0.8, 0.85, 1.05), p_shadow);
    vec3 lit = col * (1.0 + tint * 0.55 * p_light) + tint * 0.1 * p_light;
    return mix(dark, lit, sat(m));
}
