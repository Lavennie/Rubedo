float edge(vec2 uv, float r) {
    vec2 d = vec2(r) / u_res;
    float a = luma(src(uv + vec2(-d.x, -d.y))), b = luma(src(uv + vec2(0.0, -d.y))), c = luma(src(uv + vec2(d.x, -d.y)));
    float e = luma(src(uv + vec2(-d.x, 0.0))), f = luma(src(uv + vec2(d.x, 0.0)));
    float g = luma(src(uv + vec2(-d.x, d.y))), h = luma(src(uv + vec2(0.0, d.y))), i = luma(src(uv + vec2(d.x, d.y)));
    return length(vec2(c + 2.0 * f + i - a - 2.0 * e - g, g + 2.0 * h + i - a - 2.0 * b - c));
}
// picture pixels independent of the preview size
vec2 pix(vec2 uv) { return uv * u_res / u_scale; }
float paper_grain(vec2 uv) { vec2 p = pix(uv); return noise(p / 2.2) * 0.55 + noise(p / 7.0) * 0.3 + noise(p / 23.0) * 0.15; }
// flattened colour: mean of the calmest of four quadrants (Kuwahara)
vec3 kuwahara(vec2 uv, float r) {
    vec3 best = tex(uv); float low = 1e9;
    for (int q = 0; q < 4; q++) {
        vec2 dir = vec2(q == 0 || q == 3 ? -1.0 : 1.0, q < 2 ? -1.0 : 1.0);
        vec3 s = vec3(0.0), s2 = vec3(0.0);
        for (int j = 0; j < 5; j++) for (int i = 0; i < 5; i++) {
            vec3 c = src(uv + dir * vec2(i, j) * r / 4.0 / u_res); s += c; s2 += c * c;
        }
        s /= 25.0; float v = dot(s2 / 25.0 - s * s, vec3(1.0));
        if (v < low) { low = v; best = s; }
    }
    return best;
}

vec3 line_color(vec2 uv) {
    if (p_mode == 1) return p_color;
    if (p_mode == 2) return hsv2rgb(vec3(fract(uv.x + uv.y * 0.5 + t_speed), 0.9, 1.0));
    vec3 c = blur_disc(uv, 3.0 * u_scale); return c / max(0.004, max(c.r, max(c.g, c.b)));
}
vec3 effect(vec2 uv) {
    float e = sat(edge(uv, max(1.0, u_scale)) * p_intensity);
    vec3 lines = line_color(uv) * e;
    if (p_glow > 0.0) {
        float g = 0.0;
        for (int i = 0; i < 24; i++) {
            float k = sqrt((float(i) + 0.5) / 24.0), t = float(i) * 2.39996323;
            g += sat(edge(uv + vec2(cos(t), sin(t)) * k * p_glow * 2.0 * u_scale / u_res, max(1.0, 2.0 * u_scale)) * p_intensity) * (1.0 - k * 0.6);
        }
        lines += line_color(uv) * g / 12.0;
    }
    return lines + tex(uv) * p_keep;
}
