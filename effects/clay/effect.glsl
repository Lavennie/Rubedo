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

float height(vec2 uv) {
    vec3 c = blur_disc(uv, p_size * u_scale);
    return dot(floor(c * 5.0 + 0.5) / 5.0, vec3(0.3, 0.5, 0.2)) * 0.4 + luma(c) * 0.6;
}
vec3 effect(vec2 uv) {
    float boil = floor(u_time * p_boil);
    vec2 p = pix(uv) + boil * 7.0;
    vec2 wob = (vec2(noise(p / 40.0), noise(p / 40.0 + 5.0)) - 0.5) * p_size * u_scale / u_res;
    vec2 q = uv + wob;
    vec3 c = kuwahara(q, p_size * u_scale);
    float d = p_size * 1.4 * u_scale;
    vec2 g = vec2(height(q + vec2(d / u_res.x, 0.0)) - height(q - vec2(d / u_res.x, 0.0)), height(q + vec2(0.0, d / u_res.y)) - height(q - vec2(0.0, d / u_res.y)));
    float fp = fbm(p / 130.0) * 60.0, lumps = fbm(p / 24.0) - fbm((p + 4.0) / 24.0);
    g += lumps * 0.25 + p_prints * vec2(sin(p.x / 3.5 + fp), sin(p.y / 3.5 + fp)) * 0.035 * smoothstep(0.55, 0.75, fbm(p / 80.0 + 7.0));
    vec3 n = normalize(vec3(-g * p_relief * 3.0, 0.7));
    float a = radians(p_light); vec3 l = normalize(vec3(cos(a), sin(a), 0.9));
    float diff = max(0.0, dot(n, l));
    float spec = pow(max(0.0, dot(n, normalize(l + vec3(0, 0, 1)))), 24.0);
    vec3 sat_ = sat(mix(vec3(luma(c)), c, 1.2));
    return sat_ * (0.45 + 0.85 * diff) + spec * p_gloss;
}
