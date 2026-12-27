float dots(vec2 p, float s, float a, float value) {
    vec2 q = rot(a) * p; vec2 f = mod(q, s) - s * 0.5;
    return sat(sqrt(sat(value)) * s * 0.7 - length(f) + 0.5);
}
vec3 at(vec2 p, float s, float a) { vec2 q = rot(a) * p; vec2 c = (floor(q / s) + 0.5) * s; return src(rot(-a) * c / u_res); }
vec3 effect(vec2 uv) {
    float s = max(3.0, p_size * u_scale), base = radians(p_angle); vec2 p = uv * u_res;
    if (p_mode == 0) { vec3 c = at(p, s, base); return mix(p_paper, c, dots(p, s, base, max(c.r, max(c.g, c.b)))); }
    if (p_mode == 1) {
        float an[4] = float[](0.26, 1.31, 0.0, 0.79);
        vec3 o = vec3(1.0);
        for (int i = 0; i < 4; i++) {
            float a = base + an[i]; vec3 c = at(p, s, a);
            float k = 1.0 - max(c.r, max(c.g, c.b));
            vec3 cmy = (1.0 - c - k) / max(0.001, 1.0 - k);
            float v = i == 3 ? k : cmy[i];
            float d = dots(p, s, a, v * 0.85);
            vec3 ink = i == 0 ? vec3(0, 1, 1) : i == 1 ? vec3(1, 0, 1) : i == 2 ? vec3(1, 1, 0) : vec3(0.0);
            o *= mix(vec3(1.0), ink, d);
        }
        return o;
    }
    vec3 c = at(p, s, base + 0.79);
    if (p_mode == 2) return mix(vec3(0.96, 0.93, 0.85), p_ink, dots(p, s, base + 0.79, 1.0 - luma(c)));
    vec2 q = rot(base + 0.6) * p;
    float w = (1.0 - luma(tex(uv))) * s * 0.5, d = abs(mod(q.y, s) - s * 0.5);
    return mix(vec3(0.96, 0.93, 0.85), p_ink, sat(w - d + 0.5));
}
