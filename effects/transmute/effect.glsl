float seg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; return length(pa - ba * sat(dot(pa, ba) / max(dot(ba, ba), 1e-8))); }
float gl(float d, float w) { return exp(-d * d / (w * w)); }
float ink(float d) { return sat(0.5 - d * u_res.y); }                       // filled where d < 0
float stroke(float d, float w) { return sat((w - abs(d)) * u_res.y + 0.5); }   // line of half width w
float moment(float dur, float every) { float t = every > 0.0 ? mod(u_time, every) : u_time; return t / max(dur, 0.001); }
float poly_sd(vec2 p, float n, float r) { float a = atan(p.x, -p.y), k = TAU / n; return cos(floor(0.5 + a / k) * k - a) * length(p) - r; }
float star_sd(vec2 p, float n, float r, float inner) {
    float k = PI / n, a = mod(atan(p.x, -p.y), 2.0 * k) - k; vec2 q = length(p) * vec2(cos(a), abs(sin(a)));
    vec2 A = vec2(r, 0.0), B = inner * vec2(cos(k), sin(k)), e = B - A, w = q - A;
    float d = length(w - e * sat(dot(w, e) / dot(e, e)));
    return d * sign(e.x * w.y - e.y * w.x) * -1.0;
}

vec3 effect(vec2 uv) {
    vec2 p = rel(uv, vec2(p_center_x, p_center_y)); vec3 col = tex(uv);
    float reach = p_radius + p_spread * u_time * 0.5, n = fbm(uv * vec2(aspect(), 1.0) * 9.0);
    float d = length(p) + (n - 0.5) * 0.22 - reach;
    if (d > 0.04) return col;
    float l = luma(col), px = 1.5 / u_res.y;
    float relief = (luma(src(uv - vec2(2.0 * u_scale) / u_res)) - luma(src(uv + vec2(2.0 * u_scale) / u_res)));
    vec2 q = uv * vec2(aspect(), 1.0);
    float grain = fbm(q * 55.0) - 0.5;
    vec3 v = voronoi(q * (p_style == 3 ? 14.0 : 7.0) + fbm(q * 5.0) * 0.8, 0.0);
    vec3 stone = mix(p_color * 0.35, p_color2, sat(l * 1.05 + relief * 2.2 + grain * 0.35));
    if (p_style == 1) { float band = 0.5 + 0.5 * sin(l * 9.0 + relief * 14.0 + q.y * 3.0 - u_time); stone = mix(p_color * 0.3, p_color, sat(l * 1.5)) + p_color2 * (pow(band, 6.0) * 0.6 + max(relief, 0.0) * 2.5); }
    else if (p_style == 2) stone = mix(src(uv + grain * 0.02) * vec3(0.7, 0.9, 1.1), mix(p_color, p_color2, sat(l + grain)), 0.62) + p_color2 * pow(sat(1.0 - (v.y - v.x) * 2.5), 4.0) * 0.5;
    else if (p_style == 3) { float facet = hash11(v.z * 91.0); stone = mix(p_color * 0.25, p_color2, sat(l * 0.7 + facet * 0.6 - 0.1)) + pow(sat(sin(facet * 40.0 + u_time * 2.0 + v.x * 3.0)), 12.0) * 0.8; }
    else if (p_style == 4) stone = p_color + p_color2 * (pow(sat(l * 0.8 + relief * 3.0), 3.0) * 0.8 + pow(sat(noise(q * 4.0 + relief * 8.0)), 8.0) * 0.5);
    else if (p_style == 5) { float g = fract(fbm(vec2(q.x * 2.0, q.y * 0.5)) * 14.0 + l * 1.5); stone = mix(p_color, p_color2, sat(l * 0.8 + smoothstep(0.2, 0.7, g) * 0.4 - 0.1 + relief * 2.0)); }
    else if (p_style == 6) { float facet = hash11(v.z * 37.0); stone = mix(p_color * 0.3, p_color2, sat(l * 0.75 + facet * 0.35 - 0.15 + relief * 2.0)) + pow(sat(sin(facet * 30.0 + q.x * 8.0 + u_time)), 18.0) * 0.7; }
    else if (p_style == 7) { float vein = pow(1.0 - abs(sin(q.x * 6.0 + fbm(q * 4.0) * 9.0)), 9.0); stone = mix(p_color2 * (0.45 + l * 0.65), p_color * 0.6, vein) + relief * 1.2; }
    else if (p_style == 8) { float gloss = pow(sat(relief * 6.0 + 0.3), 3.0); stone = mix(p_color * 0.6, p_color2, sat(l * 0.85 + relief * 3.0)) + gloss * 0.3; }
    else if (p_style == 9) { float tuft = fbm(q * 90.0); stone = mix(p_color, p_color2, sat(tuft * 1.7 - 0.6 + relief * 2.0)) * (0.45 + l * 0.9); }
    float crack = smoothstep(0.05, 0.0, v.y - v.x) * p_cracks * sat((-d) * 6.0);
    stone = mix(stone, stone * 0.3, crack);
    vec3 done = mix(stone, col, sat(d / px + 0.5));
    return done + p_color2 * gl(d, 0.012) * p_edge * step(reach, 2.4);
}
