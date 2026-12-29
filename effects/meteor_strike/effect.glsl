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

vec3 firecolor(float h) { return sat(vec3(h * 2.2, h * h * 1.5 - 0.02, pow(h, 4.0) * 1.1)); }

vec3 effect(vec2 uv) {
    float t = u_time - p_start;
    float after = t - p_flight;
    float shake = after > 0.0 ? exp(-after * 3.0) * 0.022 * p_shake : 0.0;
    vec2 uvs = uv + vec2(sin(after * 61.0), cos(after * 77.0)) * shake;
    vec3 col = src(uvs);
    if (t < 0.0) return col;
    vec2 A = vec2(p_x1 * aspect(), p_y1), B = vec2(p_x2 * aspect(), p_y2), p = uvs * vec2(aspect(), 1.0);
    vec2 dir = normalize(B - A + 1e-4), nr = vec2(-dir.y, dir.x);
    if (after <= 0.0) {
        float k = t / p_flight; vec2 at = mix(A, B, k * k * 0.5 + k * 0.5); vec2 d = p - at;
        float back = -dot(d, dir), side = dot(d, nr), S = 0.028 * p_size;
        float len = 0.4 * p_trail * (0.3 + k);
        float n = fbm(vec2(back * 16.0 - u_time * 9.0, side * 30.0));
        float tail = gl(side + (n - 0.5) * 0.05 * sat(back * 6.0), S * (0.8 + back * 3.0)) * sat(1.0 - back / max(len, 1e-3)) * step(0.0, back + S * 0.4);
        col = screen(col, p_color * gl(length(d), S * 4.0) * 0.6);
        col = mix(col, firecolor(sat(tail * (0.65 + n))), sat(tail * (n + 0.55)));
        float rr = length(d) - S * (0.75 + 0.4 * noise(rot(u_time * 3.0) * d / S * 2.0));
        col = mix(col, mix(vec3(0.16, 0.09, 0.07), p_color2, sat(dot(d, dir) / S + noise(d * 150.0) - 0.5)), ink(rr));
        col = screen(col, p_color2 * gl(length(d - dir * S * 0.7), S * 0.9) * 0.9);
    } else {
        float k = after / 1.6, R = 0.28 * p_blast; vec2 d = p - B; float r = length(d), a = atan(d.y, d.x);
        col = mix(col, col * 0.3, smoothstep(R * 0.55, 0.0, length(d * vec2(1.0, 2.6))) * step(0.001, p_blast));
        float n = afbm(a, 4.0, r * 9.0 - after * 2.5), n2 = fbm(d * 17.0 - vec2(0.0, after * 1.4));
        float grow = 1.0 - exp(-after * 6.0);
        vec2 up = d + vec2(0.0, after * 0.07);
        float fire = sat((R * grow * (0.55 + 0.9 * n) - length(up * vec2(1.0, 1.15))) / (R * 0.45 + 1e-4)) * step(0.001, R);
        float heat = fire * (1.25 - k * 1.1) * (0.6 + n2);
        col = mix(col, mix(vec3(0.17, 0.13, 0.12) * (0.6 + n2), firecolor(sat(heat)), sat(heat * 1.6)), sat(fire * 2.2) * (1.0 - smoothstep(0.65, 1.2, k)));
        col = screen(col, p_color * gl(r - after * 1.1, 0.012 + after * 0.025) * exp(-after * 2.5) * p_blast);
        for (int i = 0; i < 40; i++) {
            float f = float(i); vec2 h = hash22(vec2(f, 8.0));
            float ang = PI + h.x * PI, sp = (0.25 + h.y * 0.75) * p_blast;
            vec2 v = vec2(cos(ang), sin(ang)) * sp, at = B + v * after + vec2(0.0, 0.7 * after * after);
            vec2 vel = v + vec2(0.0, 1.4 * after); float sl = length(vel);
            float sd = seg(p, at, at - vel / max(sl, 1e-3) * min(sl * 0.05, 0.04));
            col = screen(col, mix(p_color, p_color2, h.y) * gl(sd, 0.0022 + 0.002 * h.x) * sat(1.0 - after / (0.5 + h.y)));
        }
        col += p_color2 * exp(-after * 9.0) * sat(p_blast);
    }
    return col;
}
