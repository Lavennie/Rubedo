float gl(float d, float w) { return exp(-d * d / (w * w)); }
vec3 effect(vec2 uv) {
    vec3 col = tex(uv); vec2 p = uv * vec2(aspect(), 1.0), d = p - vec2(p_center_x * aspect(), p_center_y);
    float T = (u_time - p_start) / p_duration; if (p_repeat == 1) T = 1.0 - abs(mod(max(T, 0.0), 2.0) - 1.0);
    float k = sat(T), r = length(d), a = atan(d.y, d.x);
    float n = fbm(p * 7.0) - 0.5, reach = k * p_radius * 1.15;
    if (p_kind == 2 || p_kind == 3) n = (abs(fract(a * 3.0 + noise(p * 9.0)) - 0.5) - 0.25) * 0.55 + (fbm(p * 18.0) - 0.5) * 0.5;
    if (p_kind == 1) n = (fbm(p * 5.0 + fbm(p * 13.0)) - 0.5) * 1.6;
    float v = reach - r + n * p_ragged * 0.55;
    if (k <= 0.0) return p_kind == 0 ? vec3(luma(col)) : col;
    float m = smoothstep(0.0, 0.015, v), rim = exp(-abs(v) * 30.0) * step(0.001, k) * (1.0 - smoothstep(0.9, 1.0, k));
    vec3 done = col;
    if (p_kind == 0) return mix(vec3(luma(col)), col, m) + p_color * rim * p_edge * 0.6;
    if (p_kind == 1) done = p_color * (0.75 + 0.35 * fbm(p * 30.0)) + luma(col) * 0.06;
    else if (p_kind == 2) { vec3 w = voronoi(p * 24.0, 0.0); float f = hash11(w.z * 41.0); done = mix(col, p_color * (0.45 + f * 0.9), 0.72) + pow(sat(sin(f * 40.0 + u_time * 2.0 + w.x * 4.0)), 14.0) * 0.8 + smoothstep(0.1, 0.0, w.y - w.x) * 0.5; }
    else if (p_kind == 3) { vec3 w = voronoi(p * 11.0 + fbm(p * 20.0), 0.0); done = mix(src(uv + (w.z - 0.5) * 0.012), p_color, 0.45) + pow(sat(1.0 - (w.y - w.x) * 3.0), 4.0) * 0.45 + pow(fbm(p * 90.0), 3.0) * 0.5; }
    else if (p_kind == 4) { done = col * vec3(0.8, 1.0, 0.75); vec2 g = p * 17.0, id = floor(g);
        for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) { vec2 c = id + vec2(i, j), h = hash22(c); vec2 at = (c + h) / 17.0;
            float born = sat((reach - length(at - vec2(p_center_x * aspect(), p_center_y)) + (h.x - 0.5) * p_ragged * 0.2) * 7.0); if (born <= 0.0) continue;
            float s = (0.022 + 0.02 * h.y) * born; vec3 sp = sprite(h.x < 0.6 ? 5 : 6, rot(h.y * 6.0 + born * 2.0) * (p - at) / s, 1.4 / (s * u_res.y), h.x, u_time);
            vec3 petal = h.y < 0.5 ? p_color : h.y < 0.75 ? vec3(1.0) : vec3(1.0, 0.85, 0.3); done = mix(done, mix(petal, vec3(1.0, 0.75, 0.15), sp.y) * sp.z, sp.x); m = max(m, sp.x); } }
    else if (p_kind == 5) done = col * 0.12 + p_color * (0.5 + fbm(p * 5.0 - vec2(0.0, u_time * 0.3)));
    else if (p_kind == 6) { vec3 w = voronoi(p * 9.0 + vec2(fbm(p * 14.0 + floor(u_time * 9.0) * 0.3)), 0.0); float line = smoothstep(0.07, 0.0, w.y - w.x);
        done = col * 0.6 + p_color * (line * 1.5 + exp(-(w.y - w.x) * 9.0) * 0.45); }
    else if (p_kind == 7) { float s = 14.0 * u_scale; vec2 c = (floor(uv * u_res / s) + 0.5) * s / u_res; done = src(c) * (0.85 + 0.3 * hash21(floor(uv * u_res / s))) ; done = mix(done, p_color, step(0.93, hash21(floor(uv * u_res / s) + floor(u_time * 6.0))));
        m = smoothstep(0.0, 0.015, reach - length((c - vec2(p_center_x, p_center_y)) * vec2(aspect(), 1.0)) + (hash21(c * 97.0) - 0.5) * p_ragged * 0.3); }
    else if (p_kind == 8) { vec2 px = vec2(1.5 * u_scale) / u_res; float gx = luma(src(uv + vec2(px.x, 0.0))) - luma(src(uv - vec2(px.x, 0.0))), gy = luma(src(uv + vec2(0.0, px.y))) - luma(src(uv - vec2(0.0, px.y)));
        float ink = sat(length(vec2(gx, gy)) * 3.5), hatch = step(0.55, fract((p.x + p.y) * 90.0)) * sat(0.6 - luma(col)); done = mix(vec3(0.96, 0.94, 0.89), p_color, sat(ink + hatch * 0.8)); }
    else if (p_kind == 9) { done = col * (1.0 + 0.6 * exp(-v * 7.0)) + p_color * exp(-v * 9.0) * 0.45; rim *= 1.6; }
    else if (p_kind == 10) { done = col * p_color * 2.0 * 0.75 + p_color * 0.12; vec2 g = p * 40.0; done += gl(length(fract(g) - 0.2 - 0.6 * hash22(floor(g))), 0.09) * step(0.9, hash21(floor(g) + 5.0)) * (0.6 + 0.4 * sin(u_time * 3.0 + hash21(floor(g)) * 30.0)); }
    else if (p_kind == 11) { float f = fbm(p * 6.0 + fbm(p * 11.0)); float vein = pow(sat(1.0 - abs(f - 0.5) * 9.0), 2.0); done = col * (1.0 - vein * 0.6) + p_color * vein * (1.0 + 0.6 * pow(sat(sin(u_time * 2.0 - r * 20.0)), 8.0)); }
    else done = screen(col * 0.55, hsv2rgb(vec3(fract(r * 1.6 - u_time * 0.25), 0.7, 1.0)) * (0.35 + 0.5 * luma(col)));
    col = mix(col, done, m);
    return col + (p_kind == 1 || p_kind == 5 || p_kind == 8 ? p_color * 0.2 : p_color) * rim * p_edge * (p_kind == 1 || p_kind == 5 ? 0.3 : 0.75);
}
