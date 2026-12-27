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
    vec2 wob = (vec2(noise(p / 14.0), noise(p / 14.0 + 7.0)) - 0.5) * p_size * u_scale / u_res;
    vec3 c = kuwahara(uv + wob, p_size * 0.6 * u_scale);
    vec3 h = rgb2hsv(c);
    float n = float(p_levels);
    h.y = sat(h.y * p_saturation); h.z = floor(h.z * n + 0.5) / n; h.x = floor(h.x * 24.0 + 0.5) / 24.0;
    vec3 o = hsv2rgb(h) * p_paper;
    vec2 q = rot(0.6 + floor(h.x * 6.0) * 0.5) * p;
    float streak = noise(vec2(q.y / (p_size * 0.55), q.x / (p_size * 14.0)));
    float overlap = step(0.6, noise(vec2(q.y / p_size + 9.0, q.x / (p_size * 9.0))));
    o = mix(o, p_paper, p_streaks * smoothstep(0.62, 0.95, streak) * 0.45);
    o *= 1.0 - p_streaks * overlap * 0.1;
    o = mix(o, p_paper, smoothstep(0.93, 1.0, luma(c)));
    float e = edge(uv + wob * 0.4, max(1.0, 1.6 * u_scale));
    return o * (1.0 - sat((e - 0.3) * 1.6) * sat(p_outline));
}
