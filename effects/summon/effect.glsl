float gl(float d, float w) { return exp(-d * d / (w * w)); }
vec3 effect(vec2 uv) {
    vec3 col = tex(uv); float T = u_time - p_start; if (p_every > 0.0 && T > 0.0) T = mod(T, p_every);
    float k = T / p_duration; if (T < 0.0 || k > 1.0) return col;
    vec2 q = (uv - vec2(p_center_x, p_center_y)) * vec2(aspect(), 1.0) / p_radius; float r = length(q);
    float env = smoothstep(0.0, 0.12, k) * smoothstep(1.0, 0.6, k);
    if (p_kind == 0) { float w = 0.75 * smoothstep(0.0, 0.2, k) * (1.0 - smoothstep(0.7, 1.0, k)) + 0.001; float beam = exp(-pow(q.x / w, 4.0)) * step(q.y, 0.05);
        float floor_ = gl(length(q * vec2(1.0, 3.6)) - w * 1.25, 0.12); float streak = 0.7 + 0.5 * noise(vec2(q.x * 14.0, q.y * 2.0 + T * 9.0));
        vec3 light = p_color * (beam * streak * 0.9 + floor_) + vec3(beam * exp(-pow(q.x / w * 2.5, 2.0)) * 0.7);
        for (int i = 0; i < 26; i++) { float fi = float(i); float y = -fract(hash11(fi) + T * (0.5 + hash11(fi + 2.0))) * 3.0; light += p_color * gl(length(q - vec2((hash11(fi + 7.0) - 0.5) * w * 2.0, y)), 0.035) * env; }
        return screen(col, light * env * 1.2); }
    if (p_kind == 1) { float grow = 1.0 - exp(-k * 7.0);
        for (int i = 0; i < 16; i++) { float fi = float(i), a = fi / 16.0 * TAU + hash11(fi) * 0.5; vec2 at = vec2(cos(a) * 0.85, sin(a) * 0.55 - 0.5) * grow * (0.6 + 0.6 * hash11(fi + 3.0)) - vec2(0.0, k * 0.35);
            float R = (0.28 + 0.3 * hash11(fi + 9.0)) * grow * (1.0 - k * 0.85); float d = length(q - at) - R - 0.06 * (noise(q * 6.0 + fi) - 0.5);
            float m = sat(0.5 - d * p_radius * u_res.y * 0.5) * (1.0 - smoothstep(0.65, 1.0, k));
            col = mix(col, p_color * (0.78 + 0.3 * sat((at.y - q.y) / max(R, 0.01) * 0.5 + 0.5)), m); }
        return col; }
    if (p_kind == 2) { float flash = exp(-T * 7.0) + 0.5 * exp(-abs(T - 0.22) * 20.0); float x = (fbm(vec2(q.y * 2.0, floor(T * 18.0))) - 0.5) * 1.3 * sat(-q.y * 0.8);
        float bolt = step(q.y, 0.0) * (gl(q.x - x, 0.03) + gl(q.x - x, 0.2) * 0.4);
        col = col * (1.0 - 0.45 * env) + p_color * flash * 0.3 + (vec3(1.0) * bolt + p_color * bolt) * sat(flash * 1.6);
        col = screen(col, p_color * gl(length(q * vec2(1.0, 3.0)) - k * 3.0, 0.14) * (1.0 - k));
        float crack = smoothstep(0.05, 0.0, abs(afbm(atan(q.y, q.x), 5.0, r * 2.0) - 0.5)) * step(length(q * vec2(1.0, 3.0)), 1.3) * step(-0.1, q.y);
        return mix(col, vec3(0.04), crack * (1.0 - smoothstep(0.7, 1.0, k))); }
    if (p_kind == 3) { float open_ = sin(sat(k) * PI); vec2 z = q - vec2(0.0, -1.0); float jag = (noise(vec2(z.y * 5.0, floor(T * 12.0))) - 0.5) * 0.14;
        float w = max(0.0, 1.0 - z.y * z.y / 1.7) * open_ * 0.6; float d = abs(z.x + jag) - w;
        vec2 g = rot(T) * z * 9.0; vec3 inside = vec3(0.02, 0.0, 0.06) + p_color * fbm(z * 3.0 + vec2(0.0, T)) * 0.5 + gl(length(fract(g) - 0.5), 0.1) * step(0.75, hash21(floor(g)));
        col = mix(col, inside, sat(-d * 40.0) * step(0.01, w));
        return screen(col, (p_color * gl(d, 0.09) * 1.4 + gl(d, 0.022)) * step(0.01, w)); }
    if (p_kind == 4) { for (int i = 0; i < 5; i++) { float fi = float(i); float y = -fract(T * 0.9 + fi * 0.2) * 2.4; float d = abs(length(vec2(q.x, (q.y - y) * 3.2)) - 0.85);
            col = screen(col, (p_color * gl(d, 0.09) + gl(d, 0.025) * 0.7) * env); }
        float body = gl(q.x, 0.65) * smoothstep(-2.6, -2.0, q.y) * step(q.y, 0.0); float lines = step(0.55, fract(q.y * 14.0 - T * 8.0));
        return screen(col, p_color * body * (0.18 + 0.4 * lines) * env + vec3(body * exp(-abs(k - 0.45) * 12.0))); }
    if (p_kind == 5) { float pool = length(q * vec2(1.0, 3.4)) - 1.2 * smoothstep(0.0, 0.35, k) * smoothstep(1.0, 0.75, k) - (fbm(q * 4.0 + T) - 0.5) * 0.4;
        col = mix(col, vec3(0.01, 0.0, 0.03), sat(0.5 - pool * 12.0));
        col = screen(col, p_color * gl(pool, 0.1) * 2.0 * env);
        float wisp = sat(fbm(vec2(q.x * 3.0, q.y * 1.6 + T * 2.2)) * 2.2 - 0.9) * gl(q.x, 0.9) * smoothstep(-2.0, -0.2, q.y) * step(q.y, 0.1);
        return mix(col, p_color * 0.6, wisp * env); }
    if (p_kind == 6) { for (int i = 0; i < 34; i++) { float fi = float(i); vec2 h = hash22(vec2(fi, 2.0)); float t = sat(k * 1.9 - h.x * 0.8); if (t <= 0.0) continue;
            vec2 at = mix(vec2((h.y - 0.5) * 5.0 + 1.2, -5.0), vec2((h.y - 0.5) * 1.3, -hash11(fi + 4.0) * 1.3), t * t); vec2 dir = normalize(vec2(-0.35, 1.0));
            float trail = c_seg(q, at, at - dir * (1.0 - t) * 1.3);
            col = screen(col, p_color * (gl(trail, 0.02) * (1.0 - t) + gl(length(q - at), 0.06) * (1.0 - smoothstep(0.9, 1.0, k)) + gl(length(q - at), 0.2) * 0.2)); }
        return screen(col, p_color * gl(r, 0.9) * exp(-abs(k - 0.6) * 10.0)); }
    if (p_kind == 7) { vec2 z = q - vec2(sin(T * 30.0) * 0.05 * sat(k * 2.0) * step(k, 0.55), -0.72); float apart = smoothstep(0.55, 0.75, k);
        float zig = abs(fract(z.x * 3.0) - 0.5) * 0.3 - 0.08; float side = z.y < zig ? -1.0 : 1.0;
        vec2 w = z - vec2(side * apart * 0.25, side < 0.0 ? -apart * 1.5 : apart * 0.15); w = rot(side < 0.0 ? apart * 1.3 : 0.0) * w;
        float egg = c_ell(w, vec2(0.6, w.y < 0.0 ? 0.8 : 0.68)); float cut = side < 0.0 ? w.y - (abs(fract(w.x * 3.0) - 0.5) * 0.3 - 0.08) : (abs(fract(w.x * 3.0) - 0.5) * 0.3 - 0.08) - w.y;
        float d = max(egg, cut), px = 1.5 / (u_res.y * p_radius);
        col = screen(col, p_color * gl(r - 0.2, 0.9) * exp(-abs(k - 0.65) * 8.0) * 1.3);
        float fade = 1.0 - smoothstep(0.85, 1.0, k);
        col = mix(col, vec3(0.2, 0.14, 0.12), sat(0.5 - (d - 0.035) / px) * fade);
        col = mix(col, p_color * (0.88 + 0.16 * sat(-w.x - w.y)) - step(0.82, noise(w * 9.0)) * 0.12, sat(0.5 - d / px) * fade);
        float crack = gl(z.y - zig, 0.02) * step(abs(z.x), 0.6 * sat(k * 2.6 - 0.4)) * step(k, 0.55);
        return mix(col, vec3(0.15, 0.08, 0.08), sat(crack)); }
    vec2 z = q - vec2(0.0, -1.5 + 0.7 * (1.0 - smoothstep(0.0, 0.5, k))); float sh = min(length(z - vec2(0.0, -0.3)) - 0.6, c_ell(z - vec2(0.0, 0.9), vec2(1.3, 1.0)));
    sh = min(sh, c_tri(vec2(abs(z.x), z.y), vec2(0.2, -0.7), vec2(0.85, -1.4), vec2(0.62, -0.3)));
    col = mix(col, p_color, sat(0.5 - sh * 3.0) * env * 0.88);
    return col + vec3(1.0, 0.2, 0.1) * gl(length(vec2(abs(z.x) - 0.24, (z.y + 0.33) * 2.0)), 0.1) * env * step(0.35, k);
}
