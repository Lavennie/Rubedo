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

float strokes(vec2 p, float a, float seed) {
    vec2 q = rot(a) * p; q.x += noise(q / 17.0 + seed) * 4.0;
    return noise(vec2(q.x / p_length + seed, q.y / 1.8 + seed)) * 0.75 + noise(vec2(q.x / (p_length * 0.4), q.y / 3.7 + seed)) * 0.25;
}
vec3 effect(vec2 uv) {
    float boil = floor(u_time * p_boil);
    vec2 p = pix(uv) + boil * 17.0;
    vec3 c = blur_disc(uv, 1.5 * u_scale);
    float dark = 1.0 - luma(c), a = radians(p_angle);
    float s1 = strokes(p, a, 1.0), s2 = strokes(p, a + 1.25, 7.0);
    float cover = sat((dark * 1.1 + 0.3) * p_density - (s1 - 0.35) * 1.5);
    float cross_ = sat((dark - 0.55) * 2.0) * sat(1.0 - (s2 - 0.3) * 2.0);
    vec3 sat_ = sat(mix(vec3(luma(c)), c, 1.35));
    vec3 o = mix(p_paper, sat_ * p_paper, sat(cover));
    o = mix(o, sat_ * 0.65, cross_ * p_density * 0.7);
    float e = edge(uv + (noise(p / 9.0) - 0.5) * 3.0 * u_scale / u_res, max(1.0, u_scale * 1.5));
    o = mix(o, sat_ * 0.3, sat(e - 0.18) * p_outline * (0.6 + 0.4 * s1));
    return o * (0.93 + 0.14 * paper_grain(uv));
}
