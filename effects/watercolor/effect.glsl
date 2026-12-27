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
    vec2 p = pix(uv);
    vec2 wob = vec2(fbm(p / 40.0), fbm(p / 40.0 + 19.0)) - 0.5;
    wob += (vec2(noise(p / 6.0), noise(p / 6.0 + 5.0)) - 0.5) * 0.25;
    vec2 q = uv + wob * p_bleed * 2.0 * u_scale / u_res;
    vec3 c = kuwahara(q, p_wash * u_scale);
    float e = edge(q, max(1.0, p_wash * 0.5 * u_scale));
    c *= 1.0 - sat(e - 0.1) * p_edges * 0.45;
    float pool = fbm(p / 90.0 + 3.0);
    c = 1.0 - (1.0 - c) * (0.75 + 0.5 * pool);
    c = mix(c, vec3(1.0), p_pale * smoothstep(0.45, 0.95, luma(c)));
    float g = paper_grain(uv);
    c = c * mix(vec3(1.0), p_paper_color, p_paper);
    return c * (1.0 + (g - 0.5) * p_paper * 0.3);
}
