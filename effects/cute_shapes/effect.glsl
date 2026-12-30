vec3 effect(vec2 uv) {
    face_parts = p_face;
    float R = p_radius, px0 = 1.5 / u_res.y; vec2 p = uv * vec2(aspect(), 1.0); vec3 col = tex(uv);
    for (int i = 0; i < p_count; i++) {
        float fi = float(i);
        vec4 b = buddy(i, p_count, p_move, vec2(p_center_x * aspect(), p_center_y), R * 0.95, u_time);
        vec2 q = (p - b.xy) / (R * b.zw);
        if (dot(q, q) > 4.0) continue;
        int s = p_shape == 0 ? 1 + i % 11 : p_shape; float d;
        if (s == 1) d = length(q) - 0.9;
        else if (s == 2) { vec2 z = abs(q) - 0.7; d = length(max(z, 0.0)) + min(max(z.x, z.y), 0.0) - 0.12; }
        else if (s == 3) d = c_tri(q, vec2(0.0, -0.82), vec2(-0.92, 0.66), vec2(0.92, 0.66)) - 0.14;
        else if (s == 4) { float a = mod(atan(q.x, -q.y), TAU / 5.0) - PI / 5.0; vec2 z = length(q) * vec2(cos(a), abs(sin(a))); vec2 A = vec2(1.08 * cos(PI / 5.0), 1.08 * sin(PI / 5.0)), B = vec2(0.66, 0.0); vec2 e = B - A, w = z - A; d = length(w - e * sat(dot(w, e) / dot(e, e))) * sign(e.x * w.y - e.y * w.x) - 0.08; }
        else if (s == 5) d = sd_heart(q * 0.9) * 1.1 - 0.04;
        else { int ks[6] = int[](0, 2, 8, 14, 4, 6); d = shape_sd(ks[s - 6], q) - 0.06; }
        vec3 c = mix(p_color, hsv2rgb(vec3(fract(fi * 0.19 + float(s) * 0.11), 0.55, 1.0)), p_rainbow);
        vec4 a = vec4(0.0); float px = px0 / R;
        part(a, d, c, px, 0.05);
        paint(a, max(d + 0.07, c_ell(rot(0.65) * (q - vec2(-0.36, -0.42)), vec2(0.2, 0.1))), mix(c, vec3(1.0), 0.75), px);
        int e = p_emotion == 20 ? (i * 8) % 21 : p_emotion > 20 ? p_emotion - 1 : p_emotion;   // 20 is 'each different'
        vec2 face = vec2(s == 10 ? -0.3 : 0.0, s == 3 || s == 9 ? 0.2 : 0.0); float fs = s == 4 || s == 10 || s == 6 ? 0.55 : 0.72;
        chibi_face(a, (q - face) / fs, e, u_time + fi * 2.1, px / fs);
        col = col * (1.0 - a.a) + a.rgb;
    }
    return col;
}
