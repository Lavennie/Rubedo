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
    vec2 p = pix(uv) / p_scale; vec3 c = tex(uv), paper = p_color; float g = noise(p / 2.0) * 0.5 + noise(p / 6.0) * 0.3 + fbm(p / 40.0) * 0.2;
    float shade = (g - 0.5) * 0.35;
    if (p_kind == 1) { float stain = fbm(p / 160.0); paper *= mix(vec3(1.0), vec3(0.75, 0.55, 0.32), smoothstep(0.45, 0.8, stain)); paper *= 1.0 - 0.55 * smoothstep(0.32, 0.72, length(uv - 0.5) + (fbm(p / 30.0) - 0.5) * 0.15); }
    else if (p_kind == 2) { float line = sat(1.5 - abs(mod(p.y, 36.0) - 18.0)); paper = mix(paper, vec3(0.45, 0.62, 0.9), line * 0.7); paper = mix(paper, vec3(0.9, 0.4, 0.45), sat(1.5 - abs(p.x - 100.0)) * 0.8); }
    else if (p_kind == 3) { float line = max(sat(1.3 - abs(mod(p.x, 30.0) - 15.0)), sat(1.3 - abs(mod(p.y, 30.0) - 15.0))); paper = mix(paper, vec3(0.45, 0.68, 0.75), line * 0.6); }
    else if (p_kind == 4) { vec3 a = voronoi(p / 110.0, 0.0), b = voronoi((p + 6.0) / 110.0, 0.0); shade += (a.x - b.x) * 3.5 + (fbm(p / 70.0) - fbm((p + 8.0) / 70.0)) * 1.2; }
    else if (p_kind == 5) { paper *= vec3(0.82, 0.66, 0.48); shade += (noise(vec2(p.x / 2.5, p.y / 30.0)) - 0.5) * 0.18 + sin(p.x / 7.0) * 0.035; }
    else if (p_kind == 6) { c = vec3(smoothstep(0.1, 0.9, luma(c))); vec2 q = rot(0.6) * pix(uv) / 5.0; float dot_ = length(fract(q) - 0.5); c = mix(c, vec3(step(dot_, sqrt(1.0 - c.x) * 0.72) < 0.5 ? 1.0 : 0.1), 0.75); }
    vec3 as_ink = paper * mix(vec3(1.0), c, 0.92);
    vec3 as_print = mix(c, c * paper * 1.1, 0.65);
    vec3 o = mix(as_print, as_ink, p_ink) * (1.0 + shade);
    return mix(tex(uv), o, p_amount);
}
