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
    vec2 p = uv * vec2(aspect(), 1.0), base = vec2(p_center_x * aspect(), p_center_y); float t = t_speed;
    float h = (base.y - p.y) / p_height, hc = sat(h);
    float axis = base.x + (sin(hc * 4.0 - t * 1.7) * 0.07 + sin(hc * 9.0 - t * 2.9) * 0.025) * p_sway * (0.3 + hc);
    float w = p_radius * (0.12 + 0.88 * pow(hc, 1.7)), x = (p.x - axis) / w;
    vec3 col = tex(uv);
    col = mix(col, col * vec3(0.55, 0.55, 0.6), p_storm * smoothstep(base.y, 0.0, p.y));
    float cloud = fbm(vec2(p.x * 3.0 - t * 0.4, p.y * 9.0)) ;
    col = mix(col, p_color * (0.4 + cloud * 0.5), p_storm * 1.6 * sat(smoothstep(base.y - p_height + 0.16, base.y - p_height - 0.05, p.y) * (0.4 + cloud)));
    if (h > -0.03 && h < 1.08 && abs(x) < 1.7) {
        float ang = asin(clamp(x, -1.0, 1.0));
        float n = fbm(vec2(ang * 2.6 - t * 7.0 + h * 9.0, h * 26.0 - t * 1.5)), n2 = fbm(vec2(ang * 5.0 - t * 11.0, h * 60.0));
        float body = smoothstep(1.15, 0.6, abs(x) + (n - 0.5) * 0.9) * smoothstep(-0.03, 0.04, h) * smoothstep(1.08, 0.92, h);
        vec3 c = p_color * (0.35 + 0.95 * n + 0.35 * (n2 - 0.5)) * (1.0 - 0.35 * x * x) * (1.0 - 0.25 * sat(x));
        col = mix(col, c, sat(body * (0.75 + 0.5 * n2)));
    }
    vec2 d = (p - vec2(base.x, base.y)) / vec2(p_radius * 1.3, p_radius * 0.45);
    float puff = fbm(vec2(atan(d.y, d.x) * 2.0 + t * 3.0, length(d) * 4.0 - t * 2.0));
    col = mix(col, p_color * 1.35 * (0.7 + 0.5 * puff), sat((1.2 - length(d) + (puff - 0.5) * 1.2)) * sat(p_dust * 0.8));
    for (int i = 0; i < 60; i++) {
        float f = float(i); if (f >= p_debris * 30.0) break;
        vec2 r = hash22(vec2(f, 5.0)); float hh = fract(r.x + t * 0.06 * (1.0 + r.y)), a = t * TAU * (0.9 - hh * 0.5) + r.y * 40.0;
        float ww = p_radius * (0.12 + 0.88 * pow(hh, 1.7)) * (1.05 + 0.7 * hash11(f));
        float ax = base.x + (sin(hh * 4.0 - t * 1.7) * 0.07 + sin(hh * 9.0 - t * 2.9) * 0.025) * p_sway * (0.3 + hh);
        vec2 at = vec2(ax + cos(a) * ww, base.y - hh * p_height + sin(a) * ww * 0.18);
        float s = 0.004 + 0.009 * hash11(f + 2.0) * hash11(f + 3.0);
        vec2 e = rot(a * 2.0 + f) * (p - at);
        float front = sin(a);
        if (front < 0.0 && abs(at.x - ax) < ww * 0.75) continue;
        col = mix(col, p_color * 0.28, ink(max(abs(e.x) - s, abs(e.y) - s * (0.25 + 0.6 * r.x))) * 0.95);
    }
    return col;
}
