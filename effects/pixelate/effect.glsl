vec3 pick(vec2 centre, float s) {
    if (p_smooth == 0) return src(centre / u_res);
    vec3 sum = vec3(0.0);
    for (int j = 0; j < 4; j++) for (int i = 0; i < 4; i++) sum += src((centre + (vec2(i, j) / 4.0 - 0.375) * s) / u_res);
    return sum / 16.0;
}
vec3 effect(vec2 uv) {
    float s = float(p_size) * u_scale; if (s <= 1.0) return tex(uv);
    vec2 p = uv * u_res;
    if (p_shape == 1) {
        vec2 h = vec2(s, s * 1.73205), a = mod(p, h) - h * 0.5, b = mod(p - h * 0.5, h) - h * 0.5;
        vec2 g = dot(a, a) < dot(b, b) ? a : b; return pick(p - g, s);
    }
    if (p_shape == 4) { vec2 q = vec2(p.x + p.y, p.x - p.y) / s; vec2 c = (floor(q) + 0.5) * s; return pick(vec2(c.x + c.y, c.x - c.y) * 0.5, s * 0.7); }
    if (p_shape == 5) { vec2 b = vec2(s * 2.0, s); float row = floor(p.y / b.y); vec2 q = vec2(p.x + mod(row, 2.0) * s, p.y); vec2 cell = floor(q / b), f = fract(q / b);
        vec2 centre = (cell + 0.5) * b - vec2(mod(row, 2.0) * s, 0.0); float gap = min(min(f.x, 1.0 - f.x) * b.x, min(f.y, 1.0 - f.y) * b.y);
        return pick(centre, s) * (0.65 + 0.35 * sat(gap - 0.5)); }
    if (p_shape == 6) { vec2 n = ceil(u_res / s); vec3 j = jigsaw(p / s, n); vec3 c = pick((j.xy + 0.5) * s, s);
        return c * (0.55 + 0.45 * sat(j.z * s / max(1.5, s * 0.07))) + 0.12 * (1.0 - sat((j.z * s - s * 0.07) / (s * 0.05))); }
    if (p_shape == 7) { vec2 centre = (floor(p / s) + 0.5) * s; vec3 c = pick(centre, s); vec2 d = p - centre; float r = length(d) / s;
        return c * (1.0 + 0.35 * sat((0.33 - r) * s) * sat(-dot(normalize(d + 0.001), vec2(0.6, 0.8)) + 0.3) - 0.3 * sat((r - 0.33) * s * 0.5) * sat((0.44 - r) * s * 0.5)); }
    if (p_shape == 8) { vec2 centre = (floor(p / s) + 0.5) * s; float r = length(p - centre) / s; return pick(centre, s) * sat((0.5 - r) * s * 0.7) * sat((r - 0.22) * s * 0.7); }
    if (p_shape == 9) { float x = (floor(p.x / s) + 0.5) * s; return pick(vec2(x, p.y), 2.0); }
    vec2 cell = floor(p / s), centre = (cell + 0.5) * s;
    if (p_shape == 3) { vec2 f = fract(p / s); centre += (f.x > f.y ? vec2(0.17, -0.17) : vec2(-0.17, 0.17)) * s; }
    vec3 c = pick(centre, s);
    if (p_shape == 2) c *= sat(s * 0.5 - length(p - centre) + 0.5);
    return c;
}
