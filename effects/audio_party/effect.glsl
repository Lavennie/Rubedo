vec3 combine(vec2 uv, vec3 light, float cover) {
    vec3 c = tex(uv) * (1.0 - p_darken);
    light *= p_opacity; cover = sat(cover) * p_opacity;
    if (p_blend == 1) return c + light;
    if (p_blend == 2) return c * (1.0 - cover) + light;
    if (p_blend == 3) return c + light * (1.0 - smoothstep(0.15, 0.6, luma(tex(uv))));
    if (p_blend == 4) return c * sat(vec3(1.0 - cover) + light);
    if (p_blend == 5) return mix(c, overlay(c, sat(light / max(cover, 0.05))), cover);
    if (p_blend == 6) return abs(c - sat(light));
    if (p_blend == 7) return c + light * smoothstep(0.3, 0.75, luma(tex(uv)));
    return screen(c, light);
}
float seg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; return length(pa - ba * sat(dot(pa, ba) / max(dot(ba, ba), 1e-8))); }
float gl(float d, float w) { return exp(-d * d / (w * w)); }
vec3 effect(vec2 uv) {
    vec2 p = uv * vec2(aspect(), 1.0), from_ = vec2(p_center_x * aspect(), p_center_y);
    vec3 light = vec3(0.0); float cover = 0.0, S = p_size;
    if (p_style == 0 || p_style == 7 || p_style == 8) {
        for (int k = 0; k < 4; k++) {                                        // the last few beats
            float beat = u_beats - float(k); if (beat < 1.0) break;
            float age = u_since + float(k) * 0.5; if (age > 1.6) continue;
            vec2 h = hash22(vec2(beat, 3.0)); vec2 at = vec2((0.12 + 0.76 * h.x) * aspect(), 0.12 + 0.45 * h.y);
            vec3 c = hsv2rgb(vec3(fract(beat * 0.31), 0.75, 1.0)); if (k % 2 == 0) c = mix(c, p_color, 0.5);
            int n = 14 + int(p_amount * 40.0);
            for (int i = 0; i < n; i++) {
                vec2 r = hash22(vec2(float(i), beat)); float a = r.x * TAU, sp = (0.3 + 0.7 * sqrt(r.y)) * 0.3 * S;
                vec2 pos = at + vec2(cos(a), sin(a)) * sp * (1.0 - exp(-age * 3.0)) + vec2(0.0, 0.14 * age * age);
                float life = sat(1.0 - age / 1.5), d = length(p - pos);
                if (p_style == 0) { light += c * (gl(d, 0.004 * S + 0.001) * 1.4 + gl(d, 0.018 * S) * 0.25) * life * life; cover = max(cover, gl(d, 0.005) * life); }
                else if (p_style == 7) { vec2 q = rot(a + age * 8.0 * (r.y - 0.5)) * (p - pos); float v = sat((0.006 * S - max(abs(q.x), abs(q.y) * 2.2)) * u_res.y) * sat(life * 2.5);
                    light = mix(light, hsv2rgb(vec3(r.y * 5.0, 0.7, 1.0)), v); cover = max(cover, v); }
                else if (i < n / 3) { float s = 0.028 * S * (0.5 + r.y); float v = sat(0.5 - sd_heart((p - pos) / s) * s * u_res.y) * sat(life * 2.0);
                    light = mix(light, mix(p_color, vec3(1.0, 0.3, 0.55), r.x), v); cover = max(cover, v); }
            }
        }
    } else if (p_style == 1) {
        for (int k = 0; k < 6; k++) { float fk = float(k), lvl = heard_spec(0.08 + fk * 0.16);
            vec2 at = vec2((fk + 0.5) / 6.0 * aspect(), -0.05); float a = sin(u_time * (0.7 + 0.13 * fk) + fk * 2.1 + u_beats * 0.9) * 0.6;
            vec2 d = rot(a) * (p - at); float cone = gl(d.x / max(d.y, 0.02), 0.09 * S) * smoothstep(1.3, 0.1, d.y) * step(0.0, d.y);
            light += mix(p_color, p_color2, mod(fk, 2.0)) * cone * (0.12 + lvl * lvl * 1.1) * (0.4 + p_amount); }
        cover = sat(luma(light));
    } else if (p_style == 2 || p_style == 5) {
        int n = 8 + int(p_amount * 50.0);
        for (int i = 0; i < n; i++) {
            float fi = float(i); vec2 h = hash22(vec2(fi, 9.0)); float x = fract(h.x * 7.3), lvl = heard_spec(x);
            if (p_style == 2) { vec2 at = vec2(h.x * aspect(), h.y) + vec2(sin(u_time * 0.3 + fi), cos(u_time * 0.23 + fi * 2.0)) * 0.03;
                float R = (0.012 + 0.07 * lvl * lvl) * S, d = length(p - at); float v = smoothstep(R, R * 0.7, d) * (0.15 + 0.6 * lvl) + gl(d - R * 0.9, 0.004) * lvl * 0.5;
                light += mix(p_color, p_color2, step(0.5, h.y)) * v; cover = max(cover, v); }
            else { float y = fract(h.y - u_time * (0.08 + 0.12 * fract(fi * 0.37))); float R = (0.008 + 0.028 * fract(fi * 0.71)) * S * (0.4 + 1.4 * u_level);
                vec2 at = vec2(h.x * aspect() + sin(u_time + fi) * 0.02, y * 1.2 - 0.1); float d = length(p - at);
                float v = gl(d - R, 0.0025) * 0.8 + smoothstep(R, 0.0, d) * 0.12 + gl(length(p - at + R * 0.4), R * 0.2) * 0.8;
                light += mix(p_color2, vec3(1.0), 0.4) * v; cover = max(cover, v); }
        }
    } else if (p_style == 3) {
        int n = 4 + int(p_amount * 26.0);
        for (int i = 0; i < n; i++) {
            float fi = float(i), t = u_time * 0.22 + hash11(fi), life = fract(t), id = floor(t) * 7.0 + fi; vec2 h = hash22(vec2(id, 1.0));
            vec2 at = from_ + vec2((h.x - 0.5) * 1.2 * life + sin(life * 9.0 + fi) * 0.04, -life * (0.5 + 0.4 * h.y));
            float s = 0.032 * S * (0.7 + 0.6 * h.y) * (1.0 + 0.5 * u_beat);
            vec2 q = rot(sin(u_time * 2.0 + fi) * 0.25) * (p - at) / s; if (dot(q, q) > 6.0) continue;
            float v = sat(0.5 - shape_sd(11, q) * s * u_res.y) * sat((1.0 - life) * 2.0) * sat(life * 6.0);
            vec3 c = mix(p_color, p_color2, h.x); light = mix(light, c, v) + c * gl(length(q), 1.4) * 0.15 * u_level * (1.0 - life); cover = max(cover, v);
        }
    } else if (p_style == 4) {
        float flash = exp(-u_since * 9.0) * step(1.0, u_beats);
        for (int k = 0; k < 2; k++) { float seed = u_beats * 3.0 + float(k); if (k == 1 && p_amount < 0.4) break;
            float x0 = (0.1 + 0.8 * hash11(seed)) * aspect(), x1 = from_.x + (hash11(seed + 1.0) - 0.5) * 0.7, t = sat(p.y / max(from_.y, 0.05));
            float x = mix(x0, x1, t) + (fbm(vec2(p.y * 9.0, seed)) - 0.5) * 0.3 * sin(t * PI * 0.9 + 0.15);
            float d = abs(p.x - x), on = step(p.y, from_.y) * flash;
            light += (vec3(1.0) * gl(d, 0.0025 * S) + mix(p_color2, p_color, float(k)) * exp(-d / (0.02 * S)) * 0.7) * on; }
        light += p_color2 * flash * 0.12; cover = sat(luma(light));
    } else {
        vec2 q = p - from_; float a = atan(q.x, -q.y), r = length(q); int n = 3 + int(p_amount * 14.0);
        for (int i = 0; i < n; i++) { float fi = float(i), lvl = heard_spec(fi / float(n));
            float at = (fi / float(n - 1) - 0.5) * (1.2 + u_bass) + sin(u_time * 0.8) * 0.3 + (mod(u_beats, 2.0) - 0.5) * 0.15;
            float diff = abs(a - at); float beam = gl(diff * r, 0.0025 * S) + gl(diff * r, 0.014 * S) * 0.25;
            light += mix(p_color, p_color2, fi / float(n)) * beam * (0.1 + lvl * 1.2); }
        cover = sat(luma(light));
    }
    return combine(uv, light, cover);
}
