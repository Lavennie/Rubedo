// water drops standing on glass: returns (offset from drop centre in radii, coverage, wet trail)
vec4 drops(vec2 p, float cell, float amount, float t, float running) {
    vec4 best = vec4(0.0);
    for (int layer = 0; layer < 2; layer++) {
        float cs = cell * (layer == 0 ? 1.0 : 0.45);
        vec2 q = p / cs + float(layer) * 19.3, n = floor(q);
        for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
            vec2 id = n + vec2(i, j), h = hash22(id); float h2 = hash21(id + 2.0);
            if (h2 > amount) continue;
            vec2 pos = id + 0.2 + 0.6 * h;
            float r = 0.18 + 0.22 * hash21(id + 7.0);
            vec2 d = (q - pos) / r; d.x *= 1.0 + 0.15 * sin(atan(d.y, d.x) * 3.0 + h.x * 9.0);
            float a = atan(d.y, d.x);
            float len = length(d) * (1.0 + 0.06 * sin(a * 3.0 + h.y * 12.0) + 0.04 * sin(a * 5.0 + h.x * 17.0));
            if (len < 1.0) best = vec4(d, sat((1.0 - len) * r * cs * u_res.y * 0.8 + 0.3), 0.0);
        }
    }
    if (running > 0.0) {
        float cw = cell * 1.6, col = floor(p.x / cw), h = hash11(col + 0.3);
        if (h < running) {
            float tt = t * (0.35 + h) + hash11(col) * 9.0, k = fract(tt), id = floor(tt);
            float y = pow(k, 1.6) * 1.3 - 0.1 + 0.015 * sin(k * 45.0);
            float x = (col + 0.5) * cw + (noise(vec2(p.y * 14.0, col + id)) - 0.5) * cw * 0.45;
            float r = cell * (0.3 + 0.15 * h);
            vec2 d = (p - vec2(x, y)) / r; d.y *= d.y < 0.0 ? 0.65 : 1.0;
            if (length(d) < 1.0) best = vec4(d, sat((1.0 - length(d)) * r * u_res.y * 0.8 + 0.3), 0.0);
            else if (p.y < y) {
                float trail = sat(1.0 - abs(p.x - x) / (r * 0.45)) * sat(1.0 - (y - p.y) / 0.35);
                best.w = max(best.w, trail);
                float bead = length((vec2(p.x - x, mod(p.y, r * 1.6) - r * 0.8)) / (r * 0.28));
                if (bead < 1.0 && y - p.y < 0.3) best = vec4((vec2(p.x - x, mod(p.y, r * 1.6) - r * 0.8)) / (r * 0.28), 1.0 - bead * bead, best.w);
            }
        }
    }
    return best;
}

vec3 effect(vec2 uv) {
    float cell = p_size * u_scale * 1.6 / u_res.y;
    vec4 d = drops(uv * vec2(aspect(), 1.0), cell, p_amount * energy(uv, 1.0), t_speed, p_running * energy(uv, 1.0));
    float blur = p_blur * u_scale * energy(uv, 1.0) * (1.0 - d.w);
    vec3 glass = blur > 0.5 ? blur_disc(uv, blur) : tex(uv);
    if (d.z <= 0.0) return glass;
    float r2 = min(1.0, dot(d.xy, d.xy));
    vec3 inside = src(uv - d.xy * (0.35 + 0.65 * r2) * cell * 0.45 * p_refraction / vec2(aspect(), 1.0)) * p_color;
    inside *= 1.0 - 0.45 * pow(r2, 3.0) * sat(1.0 + d.y);
    inside += pow(sat(1.0 - length(d.xy - vec2(-0.35, -0.45)) * 2.2), 2.0) * p_highlight;
    inside += 0.18 * sat(d.y) * r2 * p_highlight;
    return mix(glass, inside, d.z);
}
