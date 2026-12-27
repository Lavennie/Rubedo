float bolt(vec2 p, vec2 a, vec2 b, float seed, float jag, float w) {
    vec2 ab = b - a; float len = max(length(ab), 1e-4); vec2 d = ab / len, n = vec2(-d.y, d.x);
    float t = sat(dot(p - a, d) / len), s = dot(p - a, n);
    float off = ((fbm(vec2(t * 9.0, seed)) - 0.5) * 2.0 + (noise(vec2(t * 40.0, seed + 5.0)) - 0.5) * 0.35) * jag * sin(PI * t);
    float along = max(0.0, max(-dot(p - a, d), dot(p - a, d) - len));
    float dist = length(vec2(s - off, along));
    return sat((w - dist) * u_res.y + 0.5) + p_glow * (exp(-dist / (w * 3.0)) * 0.5 + exp(-dist / (w * 16.0)) * 0.2);
}
vec3 effect(vec2 uv) {
    vec2 p = uv * vec2(aspect(), 1.0), a = vec2(p_x1, p_y1) * vec2(aspect(), 1.0), b = vec2(p_x2, p_y2) * vec2(aspect(), 1.0);
    float seed = floor(t_rate) * 7.13, w = p_width * u_scale / u_res.y;
    float v = bolt(p, a, b, seed, p_jag, w);
    for (int i = 0; i < p_branches; i++) {
        float h = hash11(seed + float(i) * 3.1), t = 0.15 + 0.7 * h;
        vec2 s = mix(a, b, t) + vec2(-(b - a).y, (b - a).x) / max(length(b - a), 1e-4) * (fbm(vec2(t * 9.0, seed)) - 0.5) * 2.0 * p_jag * sin(PI * t);
        vec2 e = s + rot((hash11(seed + float(i) + 0.7) - 0.5) * 2.0) * (b - a) * (0.15 + 0.25 * hash11(h * 7.0));
        v += bolt(p, s, e, seed + float(i), p_jag * 0.5, w * 0.5) * 0.7;
    }
    return screen(tex(uv), p_color * v) + vec3(sat(v - 0.8));
}
