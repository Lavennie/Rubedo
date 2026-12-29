float gl(float d, float w) { return exp(-d * d / (w * w)); }
vec3 effect(vec2 uv) {
    vec3 col = tex(uv); float T = u_time - p_start; if (T < 0.0) return col;
    vec2 p = uv * vec2(aspect(), 1.0), c = vec2(p_center_x * aspect(), p_center_y);
    float base = p_size * u_scale / u_res.y * 0.5, t = T * p_speed;
    for (int i = 0; i < p_count; i++) {
        float fi = float(i); vec2 h = hash22(vec2(fi, 4.0)), h2 = hash22(vec2(fi, 19.0));
        float life = fract(t * (0.35 + 0.25 * h.y) + h.x), a = h2.x * TAU, fade = 1.0; vec2 pos; float grow = 1.0;
        if (p_motion == 0) { life = fract(t * 0.55 + h.x * 0.25); float go = 1.0 - exp(-life * 4.0); pos = c + vec2(cos(a), sin(a)) * p_radius * (0.3 + 0.9 * h2.y) * go + vec2(0.0, 0.25 * p_radius * life * life); fade = 1.0 - smoothstep(0.6, 1.0, life); grow = min(1.0, life * 9.0); }
        else if (p_motion == 1) { float vx = (h2.x - 0.5) * p_radius * 1.8, vy = -(1.4 + h2.y) * p_radius; pos = c + vec2(vx * life, vy * life + 2.4 * p_radius * life * life); fade = 1.0 - smoothstep(0.75, 1.0, life); grow = min(1.0, life * 8.0); }
        else if (p_motion == 2) { float an = fi * 0.55 + t * 1.2 - life * 5.0; pos = c + vec2(cos(an), sin(an)) * p_radius * life; fade = 1.0 - smoothstep(0.7, 1.0, life); grow = life * 0.9 + 0.2; }
        else if (p_motion == 3) { int ring = i % 4, per = max(1, p_count / 4); life = fract(t * 0.35 + float(ring) * 0.25); float an = float(i / 4) / float(per) * TAU + float(ring) * 0.4; pos = c + vec2(cos(an), sin(an)) * p_radius * life * 1.2; fade = 1.0 - smoothstep(0.7, 1.0, life); grow = min(1.0, life * 6.0); }
        else if (p_motion == 4) { float an = a + t * (0.5 + h.y) ; pos = c + vec2(cos(an), sin(an) * 0.55) * p_radius * (0.45 + 0.6 * h2.y); grow = 0.75 + 0.25 * sin(an); fade = min(1.0, T * 2.0 - h.x); }
        else if (p_motion == 5) { life = fract(t * 0.4 + h.x); pos = c + vec2(cos(a + life * 2.0), sin(a + life * 2.0)) * p_radius * 1.3 * (1.0 - life * life); fade = min(1.0, life * 4.0); grow = 1.0 - life * life * 0.8; }
        else if (p_motion == 6) { pos = c + vec2((h2.x - 0.5) * p_radius * 1.2 + sin(t * 2.0 + fi) * 0.02, -life * p_radius * 1.8); fade = sin(life * PI); grow = 0.6 + 0.5 * life; }
        else { float born = sat((t * 1.4 - h.x * 1.6) * 3.0); pos = c + vec2(cos(a), sin(a)) * p_radius * sqrt(h2.y); fade = born; grow = born + 0.3 * sin(born * PI); }
        fade = sat(fade); float s = base * (0.6 + 0.8 * h.y) * grow;
        vec2 d = p - pos; if (fade <= 0.0 || s <= 0.0 || dot(d, d) > s * s * 7.0) continue;
        int k = p_thing; float spin = k == 4 || k == 7 || k == 8 || k == 6 ? sin(T * 2.0 + fi) * 0.3 : (h2.x - 0.5) * 2.0 + T * (h.y - 0.5) * 3.0;
        vec2 q = rot(spin) * d / s; float px = 1.3 / (s * u_res.y);
        vec3 ink = mix(p_color, p_color2, step(0.5, h2.y)); float cover = 0.0; vec3 body = ink;
        if (k <= 1 || k == 4 || k == 14 || k == 15) { int ks = k == 4 ? 11 : k == 14 ? 5 : 13;
            float dd = k == 0 ? sd_heart(q) : k == 1 ? sprite(2, q, px, h.x, T).x > 0.5 ? -1.0 : 1.0 : shape_sd(ks, q);
            if (k == 1) { vec3 sp = sprite(2, q, px, h.x, T); cover = sp.x; } else cover = sat(0.5 - dd / px);
            body = ink * (1.05 - 0.2 * q.y) + 0.45 * exp(-dot(q - vec2(-0.3, -0.35), q - vec2(-0.3, -0.35)) * 14.0); }
        else if (k == 2) { vec3 sp = sprite(12, q, px, h.x, T); cover = sp.x; body = mix(p_color, p_color2, sat(q.y + 0.5)) * sp.z; }
        else if (k == 3) { vec2 z = q / vec2(max(0.15, abs(cos(T * 4.0 + fi))), 1.0); float r = length(z); cover = sat(0.5 - (r - 0.95) / px); body = mix(p_color, p_color2, step(0.68, r) * 0.6 + step(abs(z.x) , 0.13) * step(abs(z.y), 0.45)) + 0.3 * exp(-abs(z.x + z.y) * 5.0); }
        else if (k == 5) { vec3 sp = sprite(16, rot(sin(T + fi) * 0.4) * d / s, px, h.x, T); cover = sp.x; body = mix(ink, vec3(1.0, 0.95, 0.7), sp.y) * sp.z; }
        else if (k == 6) { float dd = shape_sd(12, q); cover = sat(0.5 - dd / px); body = p_color; }
        else if (k == 7) { float dd = min(length(q - vec2(0.0, -0.15)) - 0.75, max(abs(q.x) - 0.38, abs(q.y - 0.55) - 0.3)); float eyes = length(vec2(abs(q.x) - 0.3, q.y + 0.1)) - 0.22;
            cover = sat(0.5 - dd / px); body = mix(p_color, p_color2, sat(0.5 - min(eyes, length(q - vec2(0.0, 0.22)) - 0.09) / px)); }
        else if (k == 8) { float dd = max(length(q * vec2(0.9, q.y < 0.0 ? 0.95 : 1.35)) - 0.9, q.y - 0.62); cover = sat(0.5 - dd / px);
            body = hsv2rgb(vec3(fract(h2.x * 3.0), 0.55, 1.0)) * (1.0 - 0.2 * q.y); body = mix(body, vec3(0.1, 0.05, 0.12), sat(0.5 - (length(vec2(abs(q.x) - 0.3, q.y - 0.05)) - 0.11) / px)); body += exp(-dot(q - vec2(-0.35, -0.4), q - vec2(-0.35, -0.4)) * 30.0); }
        else if (k == 9) { float r = length(q); cover = gl(r - 0.85, 0.09) * 0.9 + sat(0.9 - r) * 0.18 + gl(length(q + 0.38), 0.14); cover = sat(cover); body = mix(vec3(1.0), ink, sat(r)); }
        else if (k == 10) { vec3 sp = sprite(5 + i % 3 / 2, q, px, h.x, T); cover = sp.x; body = mix(ink, vec3(1.0, 0.85, 0.2), sp.y) * sp.z; }
        else if (k == 11) { vec3 sp = sprite(17, q, px, h.x, T); cover = sp.x; body = ink * sp.z; }
        else if (k == 12) { vec3 sp = sprite(4, q, px, h.x, T); cover = sp.x; body = ink; }
        else if (k == 13) { vec3 sp = sprite(11, q, px, h.x, T); cover = sp.x; body = hsv2rgb(vec3(h2.x * 5.0, 0.7, 1.0)) * sp.z; }
        else { int sh = i % 5; cover = sat(0.5 - shape_sd(sh == 3 ? 15 : sh == 4 ? 16 : sh, q) / px); body = hsv2rgb(vec3(h2.x * 5.0, 0.6, 1.0)); }
        col = screen(col, ink * exp(-dot(d, d) / (s * s) * 0.9) * p_glow * 0.35 * fade);
        col = mix(col, sat(body), sat(cover) * fade);
    }
    return col;
}
