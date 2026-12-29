vec4 monster(vec2 q, float px, float t, int k) {
    vec4 a = vec4(0.0); float lw = 0.045; vec3 A = p_color; vec2 m = vec2(abs(q.x), q.y); vec2 face = vec2(0.0); float fs = 0.68;
    float wag = sin(t * 5.0) * 0.12;
    if (k == 0) { for (int i = -1; i <= 1; i += 2) part(a, c_ell(q - vec2(float(i) * 0.36, 0.86), vec2(0.22, 0.14)), A * 0.8, px, lw);
        part(a, c_seg(q, vec2(0.0, -0.7), vec2(wag, -1.1)) - 0.035, A * 0.8, px, lw * 0.6); part(a, length(q - vec2(wag, -1.14)) - 0.11, vec3(1.0, 0.85, 0.3), px, lw * 0.6);
        part(a, c_ell(q - vec2(0.0, 0.06), vec2(0.86, 0.82)), A, px, lw); part(a, length(q - vec2(0.0, -0.16)) - 0.4, vec3(0.98), px, lw * 0.7);
        vec2 look = vec2(sin(t * 0.8), cos(t * 1.1) * 0.5) * 0.1; float lid = smoothstep(0.92, 0.96, fract(t * 0.3));
        paint(a, length(q - vec2(0.0, -0.16) - look) - 0.19, vec3(0.1, 0.05, 0.15), px); paint(a, length(q - vec2(-0.07, -0.24) - look) - 0.065, vec3(1.0), px);
        paint(a, max(length(q - vec2(0.0, -0.16)) - 0.41, q.y + 0.57 - lid * 0.82), A * 0.85, px);
        paint(a, max(length(q - vec2(0.0, 0.34)) - 0.24, 0.34 - q.y), vec3(0.35, 0.05, 0.2), px); paint(a, c_tri(q, vec2(-0.14, 0.34), vec2(-0.02, 0.34), vec2(-0.08, 0.47)), vec3(1.0), px); return a; }
    if (k == 1) { vec2 z = rot(wag) * (q - vec2(0.45, 0.72)); part(a, min(c_seg(z, vec2(0.0), vec2(0.6, -0.05)) - 0.06, c_tri(z, vec2(0.52, -0.2), vec2(0.92, -0.14), vec2(0.6, 0.16))), A * 0.8, px, lw);
        part(a, max(length(m - vec2(0.48, -0.62)) - 0.42, -(length(m - vec2(0.24, -0.82)) - 0.42)), vec3(0.95, 0.85, 0.6), px, lw);
        part(a, c_ell(m - vec2(0.78, 0.2), vec2(0.28, 0.13)), A, px, lw); part(a, length(q - vec2(0.0, 0.08)) - 0.72, A, px, lw); part(a, c_ell(m - vec2(0.3, 0.83), vec2(0.18, 0.11)), A * 0.8, px, lw); }
    else if (k == 2) { float an = atan(q.x, q.y); float d = length(q) - 0.82 - 0.07 * abs(sin(an * 13.0 + sin(t * 3.0) * 0.4));
        for (int i = -1; i <= 1; i += 2) { part(a, c_tri(q, vec2(float(i) * 0.2, -0.7), vec2(float(i) * 0.82, -1.1), vec2(float(i) * 0.66, -0.4)), vec3(0.96, 0.9, 0.75), px, lw); part(a, c_ell(q - vec2(float(i) * 0.4, 0.88), vec2(0.24, 0.14)), A * 0.75, px, lw); }
        part(a, d, A, px, lw); paint(a, c_ell(q - vec2(0.0, 0.14), vec2(0.6, 0.52)), mix(A, vec3(1.0), 0.45), px); }
    else if (k == 3) { part(a, c_ell(q - vec2(0.0, 0.48), vec2(0.52, 0.55)), vec3(1.0, 0.93, 0.8), px, lw); float cap = max(c_ell(q - vec2(0.0, -0.16), vec2(1.08, 0.82)), q.y - 0.14);
        part(a, cap, A, px, lw); for (int i = 0; i < 5; i++) { float fi = float(i); paint(a, max(cap + 0.05, c_ell(q - vec2(-0.72 + fi * 0.36, -0.3 - 0.36 * sin((fi + 0.5) / 5.0 * PI) + 0.14 * mod(fi, 2.0)), vec2(0.15, 0.12))), vec3(1.0), px); } face = vec2(0.0, 0.44); fs = 0.55; }
    else if (k == 4) { part(a, c_seg(q, vec2(0.0, -0.66), vec2(0.16, -1.02)) - 0.1, vec3(0.35, 0.5, 0.15), px, lw);
        for (int i = -2; i <= 2; i += 2) part(a, c_ell(q - vec2(float(i) * 0.26, 0.08), vec2(0.52, 0.76 - 0.05 * abs(float(i)))), A * (1.0 - 0.07 * abs(float(i))), px, lw * 0.7);
        part(a, c_ell(q - vec2(0.0, 0.1), vec2(0.45, 0.8)), A, px, lw * 0.5); face = vec2(0.0, 0.04); }
    else if (k == 5) { part(a, c_ell(q - vec2(0.0, 0.52), vec2(0.46, 0.36)), A, px, lw); part(a, c_ell(q - vec2(0.0, -0.12), vec2(0.88, 0.78)), A, px, lw);
        for (int i = -2; i <= 2; i++) paint(a, max(abs(q.x - float(i) * 0.15) - 0.014, abs(q.y - 0.72) - 0.11), A * 0.35, px);
        paint(a, length(vec2(abs(q.x) - 0.36, q.y + 0.08)) - 0.25, A * 0.16, px); }
    else if (k == 6) { for (int i = -1; i <= 1; i += 2) { vec2 tip = vec2(float(i) * 0.52 + wag * float(i), -1.16); part(a, c_seg(q, vec2(float(i) * 0.3, -0.6), tip) - 0.04, A, px, lw * 0.6); part(a, length(q - tip) - 0.13, vec3(1.0, 0.5, 0.8), px, lw * 0.6); }
        part(a, c_ell(q - vec2(0.0, 0.66), vec2(0.34, 0.4)), A * 0.85, px, lw); part(a, c_ell(q - vec2(0.0, -0.14), vec2(0.96, 0.7)), A, px, lw); face = vec2(0.0, -0.1); fs = 0.76; }
    else if (k == 7) { part(a, c_seg(q, vec2(0.0, -0.72), vec2(0.0, -1.08)) - 0.035, A * 0.7, px, lw * 0.6); part(a, length(q - vec2(0.0, -1.12)) - 0.11, fract(t * 1.4) > 0.5 ? vec3(1.0, 0.3, 0.3) : vec3(0.5, 0.15, 0.15), px, lw * 0.6);
        part(a, length(vec2(m.x - 0.92, q.y + 0.14)) - 0.16, A * 0.7, px, lw); vec2 z = abs(q - vec2(0.0, -0.14)) - vec2(0.72, 0.46); part(a, length(max(z, 0.0)) + min(max(z.x, z.y), 0.0) - 0.16, A, px, lw);
        z = abs(q - vec2(0.0, -0.14)) - vec2(0.6, 0.36); paint(a, length(max(z, 0.0)) + min(max(z.x, z.y), 0.0) - 0.08, vec3(0.75, 0.95, 1.0), px);
        part(a, max(abs(q.x) - 0.42, abs(q.y - 0.72) - 0.2), A * 0.85, px, lw); paint(a, length(vec2(abs(q.x) - 0.14, q.y - 0.72)) - 0.07, vec3(1.0, 0.8, 0.3), px); face = vec2(0.0, -0.14); fs = 0.62; }
    else if (k == 8) { float open_ = 0.18 + 0.14 * abs(sin(t * 2.0)); vec2 z = abs(q - vec2(0.0, 0.52)) - vec2(0.84, 0.36); part(a, length(max(z, 0.0)) + min(max(z.x, z.y), 0.0) - 0.04, A, px, lw);
        paint(a, max(abs(q.x) - 0.78, abs(q.y - 0.16 + open_ * 0.5) - open_ * 0.5), vec3(0.18, 0.02, 0.08), px);
        paint(a, c_ell(q - vec2(0.2 + wag, 0.14 + 0.1), vec2(0.22, 0.3)), vec3(1.0, 0.4, 0.55), px);
        for (int i = -3; i <= 3; i++) { float x = float(i) * 0.23; paint(a, c_tri(q, vec2(x - 0.11, 0.17), vec2(x + 0.11, 0.17), vec2(x, 0.02)), vec3(1.0), px); paint(a, c_tri(q, vec2(x, 0.17 - open_), vec2(x + 0.22, 0.17 - open_), vec2(x + 0.11, 0.3 - open_)), vec3(1.0), px); }
        float lid = max(c_ell(q - vec2(0.0, 0.16 - open_), vec2(0.88, 0.7)), q.y - 0.17 + open_); part(a, lid, A * 1.12, px, lw);
        paint(a, max(lid + 0.04, abs(abs(q.x) - 0.5) - 0.08), vec3(0.95, 0.75, 0.2), px); paint(a, max(abs(abs(q.x) - 0.5) - 0.08, abs(q.y - 0.54) - 0.34), vec3(0.95, 0.75, 0.2), px);
        face = vec2(0.0, -0.22 - open_); fs = 0.55; chibi_face(a, (q - face) / fs, p_emotion, t, px / fs); return a; }
    else if (k == 9) { part(a, c_tri(q, vec2(-0.5, 0.62), vec2(0.5, 0.62), vec2(0.0, 1.9)), vec3(0.8, 0.42, 0.22), px, lw); part(a, max(abs(q.x) - 0.54, abs(q.y - 0.66) - 0.1), vec3(0.9, 0.5, 0.28), px, lw);
        part(a, min(c_seg(q, vec2(-0.5, 0.1), vec2(-0.86, 0.1)), c_seg(q, vec2(-0.86, 0.1), vec2(-0.86, -0.28))) - 0.17, A, px, lw); part(a, min(c_seg(q, vec2(0.5, -0.12), vec2(0.86, -0.12)), c_seg(q, vec2(0.86, -0.12), vec2(0.86, -0.5))) - 0.17, A, px, lw);
        float body = c_seg(q, vec2(0.0, -0.5), vec2(0.0, 0.5)) - 0.52; part(a, body, A, px, lw); for (int i = -1; i <= 1; i++) paint(a, max(body + 0.06, abs(q.x - float(i) * 0.28) - 0.016), A * 0.72, px);
        for (int i = 0; i < 5; i++) paint(a, length(q - vec2(cos(float(i)) * 0.14, -1.0 + 0.0) - vec2(sin(float(i) * 1.3) * 0.14, sin(float(i) * 2.0) * 0.07)) - 0.1, vec3(1.0, 0.5, 0.7), px); face = vec2(0.0, -0.18); fs = 0.55; }
    else if (k == 10) { float f = fbm(vec2(q.x * 3.0, q.y * 2.0 + t * 3.0)) - 0.5; float d = shape_sd(14, q * vec2(0.9, 0.78) + vec2(0.0, 0.14)) + f * 0.32 * sat(0.3 - q.y);
        paint(a, d - 0.14, vec3(0.85, 0.15, 0.02), px); paint(a, d - 0.02, A, px); paint(a, c_ell(q - vec2(0.0, 0.3), vec2(0.6, 0.55)), mix(A, vec3(1.0, 0.95, 0.4), 0.75), px); face = vec2(0.0, 0.18); }
    else { float d = c_tri(q, vec2(0.0, -0.72), vec2(-0.74, 0.6), vec2(0.74, 0.6)) - 0.3; part(a, d, A, px, lw); part(a, max(d + 0.02, max(abs(q.x) - 0.38, 0.5 - q.y)), vec3(0.13, 0.2, 0.14), px, lw * 0.6); face = vec2(0.0, 0.02); fs = 0.58; }
    chibi_face(a, (q - face) / fs, p_emotion, t, px / fs);
    return a;
}
vec3 effect(vec2 uv) {
    float R = p_radius, px0 = 1.5 / u_res.y; vec2 p = uv * vec2(aspect(), 1.0); vec3 col = tex(uv);
    for (int i = 0; i < p_count; i++) {
        vec4 b = buddy(i, p_count, p_move, vec2(p_center_x * aspect(), p_center_y), R, u_time);
        vec2 q = (p - b.xy) / (R * b.zw);
        if (abs(q.x) > 2.2 || abs(q.y) > 2.2) continue;
        vec4 a = monster(q, px0 / R, u_time + float(i) * 1.7, p_kind);
        col = col * (1.0 - a.a) + a.rgb;
    }
    return col;
}
