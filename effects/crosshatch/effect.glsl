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

vec3 effect(vec2 uv) {
    float l = luma(tex(uv)), s = max(3.0, p_spacing * u_scale), w = p_width * u_scale; vec2 p = uv * u_res;
    p += (vec2(noise(pix(uv) / 20.0), noise(pix(uv) / 20.0 + 3.0)) - 0.5) * 3.0 * u_scale;
    float ink = 0.0;
    for (int i = 0; i < 4; i++) {
        if (l > 0.85 - 0.22 * float(i)) continue;
        float a = 0.785 + float(i) * 0.785; float x = dot(p, vec2(cos(a), sin(a)));
        ink = max(ink, sat(w * 0.5 - abs(mod(x, s) - s * 0.5) + 0.5));
    }
    ink = max(ink, sat((edge(uv, max(1.0, u_scale)) - 0.25) * p_outline));
    vec3 paper = mix(p_paper, p_paper * sat(tex(uv) * 1.4 + 0.15), p_color);
    return mix(paper, p_ink, ink);
}
