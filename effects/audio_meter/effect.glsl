float seg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; return length(pa - ba * sat(dot(pa, ba) / max(dot(ba, ba), 1e-8))); }
float rbox(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
vec3 effect(vec2 uv) {
    vec2 q = rel(uv, vec2(p_center_x, p_center_y)) / p_radius; float aa = 1.5 / (u_res.y * p_radius);
    vec3 col = tex(uv), c = col; float a = 0.0;
    #define FILL(d, color) { float m_ = sat(0.5 - (d) / aa); c = mix(c, color, m_); a = max(a, m_); }
    if (p_style == 0) {
        for (int k = 0; k < 2; k++) { vec2 z = q - vec2(k == 0 ? -1.05 : 1.05, 0.0); float lvl = k == 0 ? u_level * 0.7 + u_bass * 0.3 : u_level * 0.7 + u_treble * 0.3;
            FILL(rbox(z, vec2(1.0, 0.72), 0.12), vec3(0.1)); FILL(rbox(z, vec2(0.9, 0.62), 0.06), vec3(0.96, 0.9, 0.74));
            vec2 w = z - vec2(0.0, 0.5); float ang = atan(w.x, -w.y), r = length(w);
            if (abs(ang) < 0.85) { FILL(abs(r - 0.85) - 0.012, ang > 0.45 ? vec3(0.85, 0.1, 0.05) : vec3(0.1));
                float tick = abs(fract(ang * 6.0 + 0.5) - 0.5) / 6.0 * r; FILL(max(tick - 0.008, abs(r - 0.92) - 0.06), vec3(0.15)); }
            float at = mix(-0.8, 0.8, sat(lvl)); vec2 dir = vec2(sin(at), -cos(at));
            FILL(seg(w, vec2(0.0), dir * 0.92) - 0.016, vec3(0.8, 0.12, 0.08)); FILL(length(w) - 0.09, p_color * 0.5);
            FILL(length(z - vec2(0.7, 0.45)) - 0.05, mix(vec3(0.3, 0.05, 0.05), vec3(1.0, 0.2, 0.1), sat(lvl * 3.0 - 2.0))); }
    } else if (p_style == 1) {
        float r = length(q), push = 1.0 + 0.09 * u_bass + 0.07 * u_beat;
        FILL(r - 1.25, vec3(0.09)); FILL(abs(r - 1.14) - 0.04, p_color);
        FILL(r - 1.0, vec3(0.18) * (1.0 + 0.6 * sin(r * 40.0) * step(0.86, r)));
        float cone = r / (0.84 * push); if (cone < 1.0) { c = vec3(0.07) + 0.14 * pow(sat(dot(normalize(q + 0.001), vec2(-0.6, -0.8))), 3.0) * cone + 0.02 * sin(cone * 30.0); a = 1.0; }
        float cap = 0.36 * push; vec2 z = q / cap; FILL(r - cap, mix(vec3(0.12), p_color, 0.35) + 0.5 * exp(-dot(z + 0.35, z + 0.35) * 6.0));
        c += p_color * exp(-abs(r - 1.3 - u_since * 1.6) * 9.0) * exp(-u_since * 4.0) * 0.6; a = max(a, exp(-abs(r - 1.3 - u_since * 1.6) * 9.0) * exp(-u_since * 4.0));
    } else if (p_style == 2) {
        FILL(rbox(q, vec2(1.7, 1.15), 0.08), vec3(0.06));
        vec2 g = (q + vec2(1.6, 1.05)) / vec2(3.2, 2.1); if (g.x > 0.0 && g.x < 1.0 && g.y > 0.0 && g.y < 1.0) {
            float i = floor(g.x * 16.0), y = 1.0 - g.y, row = floor(y * 18.0), lvl = heard_spec((i + 0.5) / 16.0), peak = lvl;
            for (int k = 1; k < 12; k++) peak = max(peak, heard_past((i + 0.5) / 16.0, float(k) / 63.0) - float(k) * 0.012);
            float cell = step(0.15, fract(g.x * 16.0)) * step(0.25, fract(y * 18.0));
            vec3 led = row > 14.0 ? vec3(1.0, 0.15, 0.1) : row > 10.0 ? vec3(1.0, 0.85, 0.1) : p_color;
            float on = step((row + 0.5) / 18.0, lvl) + step(abs(row - floor(peak * 17.0)), 0.5) * step(0.05, peak);
            c = mix(c, led * (on > 0.0 ? 1.0 : 0.12), cell); }
    } else if (p_style == 3) {
        FILL(rbox(q, vec2(1.7, 1.08), 0.12), vec3(0.14, 0.14, 0.16)); FILL(rbox(q - vec2(0.0, -0.18), vec2(1.45, 0.68), 0.05), vec3(0.92, 0.89, 0.8));
        FILL(rbox(q - vec2(0.0, -0.62), vec2(1.45, 0.16), 0.02), p_color); FILL(rbox(q - vec2(0.0, -0.05), vec2(0.98, 0.33), 0.3), vec3(0.08));
        for (int k = -1; k <= 1; k += 2) { vec2 z = q - vec2(float(k) * 0.62, -0.05); float r = length(z), ang = atan(z.y, z.x) + u_time * 2.5;
            FILL(r - 0.24, vec3(0.92)); FILL(max(r - 0.16, -(abs(fract(ang / TAU * 6.0) - 0.5) - 0.22) * r), vec3(0.12)); }
        for (int i = 0; i < 12; i++) { float x = -0.33 + float(i) * 0.06, h = 0.02 + 0.2 * heard_spec(float(i) / 12.0); FILL(rbox(q - vec2(x, 0.12 - h * 0.5), vec2(0.022, h * 0.5), 0.0), p_color); }
        FILL(max(abs(q.x) - (0.85 + (q.y - 0.55) * 0.5), abs(q.y - 0.8) - 0.24), vec3(0.22));
    } else {
        FILL(rbox(q, vec2(1.8, 0.85), 0.1), vec3(0.02, 0.07, 0.05));
        if (rbox(q, vec2(1.7, 0.75), 0.05) < 0.0) { vec2 f = abs(fract(q * 4.0) - 0.5); c = mix(c, vec3(0.05, 0.22, 0.14), sat((max(f.x, f.y) - 0.46) * 20.0));
            float x = (q.x + 1.7) / 3.4, age = (1.0 - x) * 0.95, lvl = heard_past(0.06, age), prev = heard_past(0.06, age + 0.03);
            float blip = max(0.0, lvl - 0.45) * 1.8, y = -blip * sin(x * 110.0) * 0.8 - (lvl - prev) * 0.5;
            float d = abs(q.y - y); c += vec3(0.2, 1.0, 0.5) * (sat((0.04 + blip * 0.1 - d) / aa) * 0.9 + exp(-d * 9.0) * 0.25) * smoothstep(0.0, 0.3, x); }
    }
    return mix(col, c, a * p_opacity);
}
