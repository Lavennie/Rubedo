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
    vec2 ab = B - A; float L = max(length(ab), 0.01); vec2 dir = ab / L, nrm = vec2(-dir.y, dir.x);
    float t = u_time - p_hit, x = dot(p - A, dir) / L, y = dot(p - A, nrm);
    if (t < 0.0) return tex(uv);
    bool whole = p_reach == 0 && (p_style == 0 || p_style >= 4);
    float x0 = 0.0, x1 = 1.0;                                  // where the cut starts and ends, in handle lengths
    if (whole) {                                               // as far as the line stays inside the picture
        x0 = -1e3; x1 = 1e3;
        for (int k = 0; k < 2; k++) {
            float o = k == 0 ? A.x : A.y, v = (k == 0 ? ab.x : ab.y), hi = k == 0 ? aspect() : 1.0;
            if (abs(v) > 1e-5) { float a0 = -o / v, a1 = (hi - o) / v; x0 = max(x0, min(a0, a1)); x1 = min(x1, max(a0, a1)); }
        }
        x0 -= 0.02; x1 += 0.02;
    }
    float sweep = sat(t / 0.1), live = p_heal > 0.0 ? 1.0 - smoothstep(p_heal * 0.5, p_heal, t) : 1.0;
    float side = y < 0.0 ? -1.0 : 1.0, slide = p_style == 0 || p_style >= 4 ? p_split * 0.07 * (1.0 - exp(-max(t - 0.12, 0.0) * 4.0)) * live : 0.0;
    vec3 col = src(uv - dir * slide * side / vec2(aspect(), 1.0));
    float shake = exp(-t * 9.0) * 0.012 * sin(t * 90.0);
    col = src(uv - dir * slide * side / vec2(aspect(), 1.0) + nrm * shake / vec2(aspect(), 1.0));
    int n = p_style == 1 ? 4 : 1;
    vec3 light = vec3(0.0);
    if (p_style == 0 || p_style >= 4) {
        float cuts = p_style == 6 ? 2.0 : 1.0;
        for (float c = 0.0; c < cuts; c += 1.0) {
            float xc = x, yc = y, a0 = x0, a1 = x1, go = sat((t - c * 0.12) / 0.1);
            if (c > 0.5) {                                       // the second stroke of the X
                vec2 m = (A + B) * 0.5, d2 = vec2(dir.y, -dir.x); if (d2.y > 0.0) d2 = -d2;
                xc = dot(p - m, d2) / L + 0.5; yc = dot(p - m, vec2(-d2.y, d2.x));
                a0 = 0.0; a1 = 1.0;
                if (whole) { a0 = -1e3; a1 = 1e3; vec2 o = m - d2 * L * 0.5, v = d2 * L;
                    if (abs(v.x) > 1e-5) { float q0 = -o.x / v.x, q1 = (aspect() - o.x) / v.x; a0 = max(a0, min(q0, q1)); a1 = min(a1, max(q0, q1)); }
                    if (abs(v.y) > 1e-5) { float q0 = -o.y / v.y, q1 = (1.0 - o.y) / v.y; a0 = max(a0, min(q0, q1)); a1 = min(a1, max(q0, q1)); }
                    a0 -= 0.02; a1 += 0.02; }
            }
            float along = (xc - a0) / max(a1 - a0, 1e-4);
            if (along < 0.0 || along > go) continue;
            float taper = whole ? 1.0 : pow(sat(sin(sat(along) * PI)), 0.8);
            if (p_style == 4) yc += ((noise(vec2(xc * 14.0, floor(u_time * 18.0))) - 0.5) * 0.05 + (noise(vec2(xc * 55.0, floor(u_time * 24.0))) - 0.5) * 0.016) * exp(-t * 1.2);
            float black = slide * 0.35 + 0.0015 * p_width;
            col = mix(col, p_style == 5 ? vec3(0.78, 0.93, 1.0) : vec3(0.03), sat((black * taper - abs(yc)) * u_res.y) * step(0.001, taper));
            if (p_style == 5) {                                  // ice grows from both lips of the cut
                float tooth = 0.012 + 0.05 * pow(noise(vec2(xc * 38.0 * L, sign(yc))), 2.0) * p_width * sat(t * 2.5);
                float ice = sat((black + tooth - abs(yc)) * u_res.y) * step(black, abs(yc)) * live;
                col = mix(col, col * 0.45 + mix(p_color, vec3(0.85, 0.97, 1.0), 0.8) * (0.45 + 0.3 * noise(p * 90.0)), ice * 0.85);
                light += vec3(0.7, 0.9, 1.0) * gl(y - y + abs(yc) - black, 0.004) * 0.6 * live;
            }
            light += vec3(1.0) * gl(yc, 0.0025 * p_width * taper + 1e-5) * taper * (exp(-t * 3.0) + 0.25 * live)
                   + p_color * gl(yc, 0.03 * p_width) * taper * (p_style == 4 ? 0.7 * live : exp(-t * 6.0));
        }
        col = screen(col, sat(light));
        return col + exp(-t * 14.0) * 0.35;
    }
    for (int i = 0; i < n; i++) {
        float off = n == 1 ? 0.0 : (float(i) - 1.5) * 0.05 * (0.6 + p_width * 0.4);
        float xx = n == 1 ? x : x + (hash11(float(i)) - 0.5) * 0.12;
        if (xx < -0.05 || xx > 1.05) continue;
        float yy = y - off - (n > 1 ? sin(xx * PI) * 0.025 : 0.0);
        float taper = pow(sat(sin(sat(xx) * PI)), 0.8) * step(xx, sweep);
        float w = 0.012 * p_width * taper;
        if (p_style == 3) {
            float n2 = noise(vec2(xx * 40.0 - u_time * 14.0, yy * 90.0));
            light += (vec3(1.0) * gl(yy, w * 0.5 + 1e-5) + p_color * (gl(yy, w * 2.5 + 1e-5) + n2 * gl(yy, w * 5.0 + 1e-5) * 0.7)) * step(0.001, taper) * live;
        } else {
            float ragged = (noise(vec2(xx * 60.0, float(i))) - 0.5) * w * 0.9;
            float d = abs(yy + ragged) - w * (p_style == 2 ? 1.7 : 1.0);
            float a = ink(d) * step(0.001, taper) * live;
            vec3 flesh = mix(p_color, p_color * 0.25, sat(1.0 - abs(yy + ragged) / max(w, 1e-4) * 0.9));
            col = mix(col, p_color * 0.9 + 0.12, sat(1.0 - d / 0.008) * 0.5 * step(0.001, taper) * live);
            col = mix(col, flesh, a);
            col += gl(yy + ragged + w * 0.7, 0.0018) * 0.35 * a;
            float cellx = floor(xx * 26.0), h = hash11(cellx + float(i) * 31.0);
            if (p_style == 2 && h > 0.55 && xx > 0.08 && xx < min(sweep, 0.92)) {
                float len = (h - 0.55) * 0.5 * (1.0 - exp(-t * 0.8));
                vec2 s = A + dir * L * (cellx + 0.5) / 26.0, q = p - s;
                float drip = seg(q, vec2(0.0), vec2(0.0, len)) - 0.0028 * p_width;
                drip = min(drip, length(q - vec2(0.0, len)) - 0.0048 * p_width);
                col = mix(col, p_color * 0.85, ink(drip) * live);
            }
        }
    }
    col = screen(col, sat(light));
    return col + exp(-t * 14.0) * 0.35;
}
