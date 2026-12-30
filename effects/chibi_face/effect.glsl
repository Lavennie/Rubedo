vec3 effect(vec2 uv) {
    face_parts = p_face;
    float R = p_radius, px0 = 1.5 / u_res.y; vec2 p = uv * vec2(aspect(), 1.0); vec3 col = tex(uv);
    vec4 b = buddy(0, 1, p_move == 2 ? 4 : p_move, vec2(p_center_x * aspect(), p_center_y), R, u_time);
    vec2 q = rot(-radians(p_tilt)) * (p - b.xy) / (R * b.zw); float px = px0 / R, lw = 0.035;
    if (dot(q, q) > 7.0) return col;
    vec4 a = vec4(0.0); int h = p_head; vec3 hair = p_hair;
    vec2 m = vec2(abs(q.x), q.y);
    float head = c_ell(q, vec2(1.0, 0.92));
    if (h == 2) part(a, c_ell(q - vec2(0.0, 0.08), vec2(1.2, 1.12)), hair, px, lw);
    if (h == 3) { float sway = sin(u_time * 2.6) * 0.06; part(a, c_ell(rot(-0.35) * (m - vec2(1.12 + sway, 0.45)), vec2(0.34, 0.8)), hair, px, lw); part(a, c_ell(q - vec2(0.0, -0.05), vec2(1.13, 1.04)), hair, px, lw); }
    if (h == 4) part(a, c_ell(q - vec2(0.0, -0.12), vec2(1.08, 0.98)), hair, px, lw);
    if (h == 5) { part(a, c_tri(m, vec2(0.28, -0.75), vec2(0.95, -1.35), vec2(0.98, -0.35)), hair, px, lw); paint(a, c_tri(m, vec2(0.5, -0.76), vec2(0.86, -1.12), vec2(0.88, -0.6)), vec3(1.0, 0.65, 0.7), px); }
    if (h == 6) { part(a, c_ell(rot(-0.18) * (m - vec2(0.48, -1.3)), vec2(0.25, 0.68)), p_skin, px, lw); paint(a, c_ell(rot(-0.18) * (m - vec2(0.48, -1.28)), vec2(0.11, 0.48)), vec3(1.0, 0.65, 0.72), px); }
    if (h == 7) part(a, c_ell(q - vec2(0.0, -0.02), vec2(1.28, 1.2)), hair, px, lw);
    if (h == 8) part(a, c_ell(q - vec2(0.0, 0.2), vec2(1.18, 1.05)), hair, px, lw);
    if (h > 0) {
        if (h == 2 || h == 3 || h == 4 || h == 8) part(a, length(vec2(m.x - 0.98, q.y - 0.12)) - 0.17, p_skin, px, lw);
        part(a, head, h == 1 || h == 6 ? p_skin : p_skin, px, lw);
        paint(a, max(head, -c_ell(q - vec2(-0.12, -0.16), vec2(1.05, 0.95))), p_skin * vec3(0.93, 0.83, 0.84), px);
    }
    chibi_face(a, (q - vec2(0.0, 0.12)) * 1.04, p_emotion, u_time, px * 1.04);
    if (h == 2 || h == 3 || h == 8) {                                     // fringe
        float tips = -0.42 + 0.16 * abs(fract(q.x * 2.2 + 0.3) - 0.5) * 2.0 + 0.16 * q.x * q.x;
        float fr = max(c_ell(q - vec2(0.0, -0.04), vec2(1.06, 0.98)), q.y - tips);
        part(a, fr, hair, px, lw); paint(a, max(fr, abs(length(q * vec2(0.85, 1.25) - vec2(0.0, 0.1)) - 0.87) - 0.05), mix(hair, vec3(1.0), 0.35), px);
    }
    if (h == 4) { float tips = -0.5 + 0.34 * abs(fract(q.x * 1.7) - 0.5) * 2.0 + 0.1 * q.x * q.x; part(a, max(head - 0.06, q.y - tips), hair, px, lw);
        for (int i = -2; i <= 2; i++) { float x = float(i) * 0.38; part(a, c_tri(q, vec2(x - 0.24, -0.82 + x * x * 0.2), vec2(x + 0.24, -0.82 + x * x * 0.2), vec2(x * 1.35 + 0.1, -1.42 + x * x * 0.45)), hair, px, lw * 0.6); } }
    if (h == 7) { part(a, max(c_ell(q - vec2(0.0, -0.02), vec2(1.22, 1.14)), -c_ell(q - vec2(0.0, 0.1), vec2(0.98, 0.9))), hair, px, lw);
        paint(a, min(c_seg(q, vec2(-0.3, 0.96), vec2(-0.34, 1.28)), c_seg(q, vec2(0.3, 0.96), vec2(0.34, 1.28))) - 0.035, vec3(0.95), px); }
    if (h == 8) { part(a, c_tri(q, vec2(-0.75, -0.72), vec2(0.75, -0.72), vec2(0.35 + 0.08 * sin(u_time * 2.0), -1.95)), hair * 0.55, px, lw);
        part(a, c_ell(q - vec2(0.0, -0.74), vec2(1.45, 0.2)), hair * 0.55, px, lw); paint(a, max(abs(q.y + 0.95) - 0.09, abs(q.x) - 0.62), vec3(1.0, 0.75, 0.2), px); }
    return col * (1.0 - a.a) + a.rgb;
}
