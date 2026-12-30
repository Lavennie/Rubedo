float c_smax(float a, float b, float k) { float h = sat(0.5 - 0.5 * (b - a) / k); return mix(b, a, h) + k * h * (1.0 - h); }

vec3 effect(vec2 uv) {
    face_parts = p_face;
    float R = p_radius, px0 = 1.5 / u_res.y; vec2 p = uv * vec2(aspect(), 1.0); vec3 col = tex(uv);
    int n = p_count; if (p_kind == 1) n = max(n, 4); if (p_kind == 4) n = max(n, 3);
    for (int i = 0; i < n; i++) {
        float fi = float(i), s = R; vec2 centre = vec2(p_center_x * aspect(), p_center_y);
        if (p_kind == 1 && i > 0) s = R * (0.45 + 0.2 * hash11(fi));
        vec4 b = buddy(i, n, p_move, centre, R * (p_kind == 1 ? 0.8 : 1.0), u_time);
        if (p_kind == 4) { s = R * (1.0 - fi * 0.13); float up = 0.0; for (int k = 0; k < i; k++) up += R * (1.0 - float(k) * 0.13) * 1.15; b = vec4(centre.x + sin(u_time * 2.0 + fi * 0.9) * R * 0.07 * fi, centre.y - up, 1.0 + 0.05 * sin(u_time * 4.0 + fi), 1.0 - 0.05 * sin(u_time * 4.0 + fi)); }
        vec2 q = (p - b.xy) / (s * b.zw);
        if (abs(q.x) > 2.6 || q.y > 1.6 || q.y < -2.6) continue;
        float W = p_wobble, beat = u_time * 4.2 + fi * 1.9, up = 0.66 - q.y;        // the base stays put, the rest jiggles
        q.x -= 0.11 * W * sin(beat * 0.75) * up * up * 0.6 + 0.035 * W * sin(beat * 1.6 + q.y * 3.5) * sat(up);
        float squish = 1.0 + 0.085 * W * sin(beat);
        q = vec2(q.x * squish, 0.66 - up * (2.0 - squish));
        vec3 c = p_rainbow > 0.0 ? mix(p_color, hsv2rgb(vec3(fract(fi * 0.23 + 0.55), 0.6, 1.0)), p_rainbow) : p_color;
        float at = atan(q.y, q.x);
        float wob = W * (0.035 * sin(at * 3.0 + u_time * 5.0 + fi) + 0.018 * sat(W - 0.8) * sin(at * 5.0 - u_time * 7.0 + fi * 3.0));
        // a plump round ball that sits on a small flat spot
        float body = length((q - vec2(0.0, -0.1)) * vec2(0.96, 1.04 + 0.06 * sat(q.y))) - 0.86 - wob;
        body = c_smax(body, q.y - 0.66, 0.14);
        float d = body;
        if (p_kind == 3) { float melt = 0.5 + 0.35 * sin(u_time * 0.8); d = c_ell(q - vec2(0.0, 0.3 * melt), vec2(0.9, 0.9 - 0.45 * melt)); d = max(d, q.y - 0.66);
            d = min(d, c_ell(q - vec2(0.0, 0.66), vec2(1.0 + 0.5 * melt, 0.13)) + 0.02 * sin(q.x * 14.0)); }
        if (p_kind == 5) { vec2 z = abs(q - vec2(0.0, -0.05)) - vec2(0.62, 0.55); d = length(max(z, 0.0)) + min(max(z.x, z.y), 0.0) - 0.18 - wob * 0.6; }
        if (p_kind == 8) d = min(length(q - vec2(0.0, -0.06)) - 0.72, c_tri(q, vec2(-0.62, -0.42), vec2(0.62, -0.42), vec2(0.0, -1.3)) - 0.03) - wob * 0.5;
        if (p_kind == 9) d = min(length(q - vec2(0.0, -0.1)) - 0.76, max(max(abs(q.x) - 0.76, -q.y - 0.1), q.y - 0.6 - 0.13 * sin(q.x * 10.0 + u_time * 5.0)));
        float px = px0 / s, lw = 0.05; vec4 a = vec4(0.0);
        if (p_kind == 6) part(a, c_tri(vec2(abs(q.x), q.y), vec2(0.2, -0.6), vec2(0.74, -1.14), vec2(0.82, -0.26)), c, px, lw);
        paint(a, d - lw, c * 0.45, px);
        float fill = sat(0.5 - d / px);
        vec3 jelly = mix(c * 0.78, c * 1.12 + 0.08, sat(0.55 - q.y * 0.6));
        jelly = mix(jelly, src(uv + q * s * vec2(0.12 / aspect(), 0.12)) * c * 1.5, p_jelly * sat(1.0 + d * 1.5));
        jelly += c * 0.5 * exp(d * 9.0) * sat(q.y + 0.3);
        a = a * (1.0 - fill) + vec4(sat(jelly) * fill, fill);
        paint(a, max(d + 0.08, c_ell(rot(0.65) * (q - vec2(-0.45, -0.45)), vec2(0.27, 0.13))), vec3(1.0), px);
        paint(a, max(d + 0.08, length(q - vec2(-0.62, -0.1)) - 0.065), vec3(1.0), px);
        if (p_kind == 2 && i == 0) { float cr = max(max(abs(q.x) - 0.45, q.y + 0.78), -q.y - 1.12 - 0.26 * abs(fract(q.x * 3.3 + 0.5) - 0.5) * 2.0 + 0.1); part(a, cr, vec3(1.0, 0.8, 0.15), px, lw); paint(a, length(q - vec2(0.0, -0.94)) - 0.075, vec3(0.9, 0.15, 0.35), px); }
        if (p_kind == 7) { part(a, c_seg(q, vec2(0.0, -0.8), vec2(0.04, -1.12)) - 0.04, vec3(0.35, 0.6, 0.2), px, lw * 0.6); float sw = sin(u_time * 3.0 + fi) * 0.15;
            part(a, c_ell(rot(0.5 + sw) * (q - vec2(-0.2, -1.2)), vec2(0.25, 0.12)), vec3(0.45, 0.8, 0.3), px, lw * 0.6); part(a, c_ell(rot(-0.5 + sw) * (q - vec2(0.28, -1.2)), vec2(0.25, 0.12)), vec3(0.45, 0.8, 0.3), px, lw * 0.6); }
        chibi_face(a, (q - vec2(0.0, p_kind == 3 ? 0.25 : 0.0)) / 0.82, p_emotion, u_time + fi * 2.0, px / 0.82);
        col = col * (1.0 - a.a) + a.rgb;
    }
    return col;
}
