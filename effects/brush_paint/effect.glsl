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
    float boil = floor(u_time * p_boil), s = p_size;
    vec2 p = pix(uv);
    vec3 col = blur_disc(uv, s * 0.5 * u_scale); float top = -1.0; float tex_ = 0.0;
    for (int layer = 0; layer < 2; layer++) {
        float cs = s * (layer == 0 ? 1.0 : 0.62);
        vec2 n = floor(p / cs);
        for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) {
            vec2 id = n + vec2(i, j) + float(layer) * 101.0 + boil * 57.0, h = hash22(id);
            float prio = hash21(id + 3.0) + float(layer);
            if (prio <= top) continue;
            vec2 centre = (n + vec2(i, j) + h) * cs;
            vec2 cuv = centre * u_scale / u_res;
            float a = radians(p_angle) + (h.x - 0.5) * 0.8;
            vec2 d = vec2(cs * 0.6) * u_scale / u_res;
            vec2 g = vec2(luma(src(cuv + vec2(d.x, 0.0))) - luma(src(cuv - vec2(d.x, 0.0))), luma(src(cuv + vec2(0.0, d.y))) - luma(src(cuv - vec2(0.0, d.y))));
            if (length(g) > 0.06) a = mix(a, atan(g.y, g.x) + PI * 0.5, p_follow);
            vec2 q = rot(a) * (p - centre);
            q = vec2(q.x, q.y);
            float len = cs * 0.5 * p_length, wid = cs * 0.55;
            float ragged = (noise(vec2(q.y / (cs * 0.09), prio * 20.0)) - 0.5) * cs * 0.6;
            float e = max(abs(q.x) + ragged - len * (1.0 - 0.3 * pow(q.y / wid, 2.0)), abs(q.y) - wid * 0.8);
            if (e < 0.0 && (layer == 0 || edge(cuv, cs * 0.3 * u_scale) > 0.25)) {
                top = prio; col = src(cuv);
                tex_ = (noise(vec2(q.y / (cs * 0.07), prio * 40.0 + q.x / (cs * 2.0))) - 0.5) + 0.15 * smoothstep(-cs * 0.15, 0.0, e);
            }
        }
    }
    return col * (1.0 + tex_ * p_bristles * 0.45);
}
