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

vec4 flame(vec2 q, float seed, float t, float ragged) {      // q: 0 at the base, -1 one flame height up
    float y = -q.y; if (y < -0.25 || y > 1.7 || abs(q.x) > 1.3) return vec4(0.0);
    float x = q.x - p_wind * y * y * 0.6;
    float n = fbm(vec2(x * 3.2 + seed, y * 2.3 - t * 3.6)), n2 = fbm(vec2(x * 7.0 + seed * 3.0, y * 4.5 - t * 6.0));
    x += (n - 0.5) * 0.8 * ragged * sat(y + 0.15);
    float w = 0.52 * sqrt(sat((y + 0.22) * 2.6)) * pow(sat(1.0 - y / 1.35), 0.85);
    float body = sat((w - abs(x)) / (w * 0.75 + 0.02));
    body *= smoothstep(0.0, 0.5, n2 + (1.0 - y) * 0.75 * ragged + (1.0 - ragged) - 0.15);
    float heat = body * (1.12 - y * 0.5) * (0.8 + 0.45 * n);
    vec3 hue = p_source == 4 ? mix(vec3(0.05, 0.15, 0.9), mix(p_color, vec3(0.3, 0.75, 1.0), 1.0), sat(heat)) + pow(sat(heat), 3.0) * 0.5
             : sat(firecolor(sat(heat)) * mix(vec3(1.0), p_color / vec3(1.0, 0.48, 0.08), 0.85));
    return vec4(hue, sat(body * 1.7));
}
vec3 effect(vec2 uv) {
    vec2 p = uv * vec2(aspect(), 1.0), b = vec2(p_center_x * aspect(), p_center_y); float t = t_speed, S = p_radius;
    vec3 col = tex(uv);
    col *= 1.0 - p_night * 0.65;
    float flick = 0.85 + 0.3 * noise(vec2(t * 8.0, 2.0));
    vec3 glowc = p_source == 4 ? vec3(0.3, 0.6, 1.0) : p_color;
    vec2 ld = p - (b - vec2(0.0, S * 0.5));
    float reach = p_source == 3 ? S * 2.0 + p_spread * 0.3 : S * 2.6;
    col *= 1.0 + glowc * exp(-dot(ld, ld) / (reach * reach)) * p_light * flick * 1.4;
    col = screen(col, glowc * gl(length(ld), S * 0.8) * 0.3 * p_light * flick);
    int n = p_source == 3 ? p_count : 1;
    for (int i = 0; i < n; i++) {
        float f = float(i), h = hash11(f + 4.0);
        vec2 at = b; float s = S;
        if (p_source == 3) { at.x += (n > 1 ? f / float(n - 1) - 0.5 : 0.0) * p_spread; at.y += (h - 0.5) * S * 0.6; s = S * 0.8; }
        vec2 q = p - at;
        if (p_source == 2 || p_source == 3) {
            float cw = s * 0.17, ch = s * (p_source == 3 ? 0.55 + 0.5 * hash11(f + 8.0) : 0.8);
            float wax = max(abs(q.x) - cw, max(-q.y - 0.0, q.y - ch));
            vec3 wc = vec3(0.93, 0.87, 0.74) * (1.05 - 0.4 * pow(abs(q.x / cw), 2.0)) * (0.7 + 0.5 * sat(1.0 - q.y / ch));
            col = mix(col, wc, ink(wax));
            col = mix(col, wc * 1.1, ink((length(q / vec2(cw, cw * 0.28)) - 1.0) * cw * 0.28));
            col = mix(col, vec3(0.1), ink(seg(q, vec2(0.0), vec2(0.0, -s * 0.08)) - s * 0.012));
            vec4 fl = flame((q + vec2(0.0, s * 0.06)) / vec2(s * 0.34, s * 0.5), f * 3.1, t + h * 5.0, 0.22);
            col = mix(col, fl.rgb, fl.a * 0.97);
            col = screen(col, glowc * gl(length(q + vec2(0.0, s * 0.25)), s * 0.3) * 0.45 * flick);
            continue;
        }
        if (p_source == 1) col = mix(col, vec3(0.3, 0.17, 0.08) * (1.0 - 0.5 * abs(q.x / (s * 0.1))), ink(seg(q, vec2(0.0, s * 0.1), vec2(s * 0.12, s * 1.7)) - s * 0.085));
        if (p_source == 0) for (int l = 0; l < 2; l++) { float side = l == 0 ? -1.0 : 1.0;
            float d = seg(q, vec2(-side * s * 0.8, s * 0.02), vec2(side * s * 0.8, s * 0.3)) - s * 0.11;
            vec2 e = rot(-side * 0.17) * q;
            vec3 wood = vec3(0.24, 0.13, 0.07) * (0.7 + 0.6 * noise(e * vec2(20.0, 130.0))) + firecolor(0.55) * smoothstep(0.62, 0.85, fbm(e * 30.0 + t)) * 0.8;
            col = mix(col, wood, ink(d)); }
        if (p_source == 5) { float w = s * 0.62 * (1.0 - 0.06 * cos(q.y / s * 3.0)); float d = max(abs(q.x) - w, max(-q.y, q.y - s * 1.3));
            vec3 metal = vec3(0.26, 0.2, 0.17) * (1.25 - 0.8 * pow(q.x / w, 2.0)) * (0.8 + 0.4 * fbm(q * 40.0));
            metal *= 1.0 - 0.3 * step(0.8, fract(q.y / s * 2.3));
            metal += firecolor(0.7) * ink(length(vec2(abs(q.x) - s * 0.25, q.y - s * 0.55)) - s * 0.07) * flick;
            col = mix(col, metal, ink(d)); }
        vec2 scale = p_source == 0 ? vec2(1.15, 1.7) : p_source == 1 ? vec2(0.6, 1.25) : p_source == 4 ? vec2(0.55, 0.8) : vec2(1.05, 1.35);
        vec4 fl = flame(q / (s * scale), 1.0, t * (p_source == 4 ? 1.6 : 1.0), p_source == 4 ? 0.3 : 1.0);
        col = mix(col, fl.rgb, fl.a * 0.95);
        for (int j = 0; j < 40; j++) {
            if (float(j) >= p_sparks * 20.0 || p_source == 4) break;
            float fj = float(j); vec2 r = hash22(vec2(fj, 6.0)); float life = fract(t * (0.35 + 0.4 * r.y) + r.x);
            vec2 sp = vec2((r.x - 0.5) * s * scale.x + sin(life * 9.0 + fj) * s * 0.25 * life + p_wind * life * life * s * 2.0, -s * 0.3 - life * s * (2.2 + 2.0 * r.y));
            col = screen(col, mix(p_color, vec3(1.0, 0.9, 0.5), r.y) * gl(length((q - sp) * vec2(1.0, 0.6)), s * 0.016 + 0.0008) * (1.0 - life) * 2.0);
        }
    }
    return col;
}
