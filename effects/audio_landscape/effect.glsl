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
    vec3 light = vec3(0.0); float cover = 0.0;
    float below = uv.y - p_horizon, span = max(1.0 - p_horizon, 0.05);
    float mid_ = 1.0 - abs(uv.x * 2.0 - 1.0);                                 // low tones in the middle
    if (p_style == 0 || p_style == 4) {
        int n = p_style == 0 ? 24 : 6;
        for (int k = n - 1; k >= 0; k--) {                                    // far to near, nearer hides farther
            float a = float(k) / float(n - 1), base = 1.0 - a * span * 0.92 - 0.02;
            float x = p_style == 0 ? (1.0 - mid_) * 0.9 : fract(uv.x * 0.7 + float(k) * 0.21);
            float h = heard_past(x, a) * p_height * (p_style == 0 ? smoothstep(0.02, 0.6, mid_) : 1.3);
            h += p_style == 0 ? (noise(vec2(uv.x * 90.0, float(k))) - 0.5) * 0.008 : noise(vec2(uv.x * 7.0, float(k) * 3.0)) * 0.05;
            float y = base - h, d = (uv.y - y) * u_res.y;
            vec3 c = mix(p_color, p_color2, a);
            if (d > 0.0) { light = p_style == 0 ? vec3(0.02, 0.01, 0.05) : c * (0.25 + 0.3 * (1.0 - a)); cover = 0.85; }
            float line = sat(1.6 * u_scale + 0.5 - abs(d));
            light = mix(light, c * 1.2, line) + c * gl(d, 7.0 * u_scale + 1.0) * 0.25 * p_glow; cover = max(cover, line);
        }
    } else if (p_style == 1) {
        if (below > 0.0) {
            float z = 0.3 / (below + 0.02), x = (uv.x - 0.5) * aspect() * z;
            float age = sat((z - 0.3 / (span + 0.02)) * 0.09);
            float h = heard_past(abs(x) * 0.45, age) * p_height * 2.0;
            float z2 = 0.3 / (below + h * sat(below * 4.0) + 0.02); float x2 = (uv.x - 0.5) * aspect() * z2;
            vec2 g = vec2(x2 * 5.0, z2 * 4.0 + u_time * 2.0), f = abs(fract(g) - 0.5);
            float line = max(sat((f.x - 0.46) * 25.0), sat((f.y - 0.45) * 20.0));
            vec3 c = mix(p_color, p_color2, sat(age * 1.6));
            light = vec3(0.03, 0.01, 0.07) * (1.0 - age) + c * (line * (0.6 + h * 5.0) + h * 1.2 * p_glow); cover = sat(below * 14.0);
        }
        light += p_color * gl(below, 0.012) * p_glow * (0.4 + u_beat);
    } else if (p_style == 2) {
        if (below > 0.0) { float v = heard_past(uv.x, below / span);
            vec3 c = v < 0.5 ? mix(vec3(0.0), p_color2, v * 2.0) : mix(p_color2, p_color, v * 2.0 - 1.0); c += pow(v, 6.0) * 0.7;
            light = c; cover = sat(v * 1.4); }
    } else {
        vec2 q = rel(uv, vec2(0.5, 0.5)); float r = max(length(q), 1e-3), a = abs(atan(q.x, q.y)) / PI;
        float depth = 0.16 / r, age = sat(depth * 0.55), v = heard_past(a * 0.9, age);
        float ringline = sat((abs(fract(depth * 5.0 - u_time * 1.5) - 0.5) - 0.42) * 14.0);
        float e = v * v;
        light = mix(p_color, p_color2, age) * (e * 1.1 + ringline * (0.15 + e)) * smoothstep(0.04, p_height + 0.1, r) * (0.6 + 0.4 * p_glow);
        cover = sat(e);
    }
    return combine(uv, light, cover);
}
