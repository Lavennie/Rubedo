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
    vec3 col = tex(uv); vec2 p = uv * vec2(aspect(), 1.0);
    vec2 px = vec2(3.0 * u_scale) / u_res;
    float edge = length(src(uv + vec2(px.x, 0.0)) - src(uv - vec2(px.x, 0.0))) + length(src(uv + vec2(0.0, px.y)) - src(uv - vec2(0.0, px.y)));
    float dist = length(p - vec2(p_center_x * aspect(), p_center_y));
    if (u_has_field == 1) dist = (1.0 - energy(uv, 0.0)) * 1.2;
    float n = fbm(p * 7.0), n2 = fbm(p * 22.0 + 9.0);
    float reach = p_radius + p_spread * u_time * 0.25;
    float v = reach - dist + (n - 0.5) * (0.25 + p_patchy * 0.9) + (n2 - 0.5) * 0.35 * p_patchy + (sat(edge * 1.5) - 0.2) * p_cling * 0.25;
    float m = smoothstep(0.0, 0.07, v) * step(0.001, reach);
    if (m <= 0.0) return col;
    float scale = p_kind == 0 ? 90.0 : p_kind == 3 ? 16.0 : p_kind == 4 ? 38.0 : 55.0;
    float h = p_kind == 3 || p_kind == 4 ? voronoi(p * scale + n2 * 2.0, 0.0).x : fbm(p * scale);
    float hx = (p_kind == 3 || p_kind == 4 ? voronoi((p + vec2(0.003, 0.003)) * scale + n2 * 2.0, 0.0).x : fbm((p + vec2(0.003)) * scale)) - h;
    vec3 c = mix(p_color, p_color2, sat((h - 0.3) * 1.6 + (n2 - 0.5)));
    float light = 1.0 + hx * 5.0 * p_relief;
    if (p_kind == 1) c = mix(c, col * vec3(0.6, 0.35, 0.2), 0.3 * (1.0 - n2));
    if (p_kind == 2) { vec2 g = p * 30.0; float ring = gl(length(fract(g) - 0.3 - 0.4 * hash22(floor(g))) - 0.22, 0.09); c = mix(p_color, p_color2, sat(ring + h - 0.4)); m *= 0.55 + 0.45 * sat(h * 1.6); }
    if (p_kind == 3) c = mix(p_color * (0.5 + luma(col)), p_color2, pow(sat(0.5 + hx * 14.0 + 0.5 * sin(u_time * 1.5 + p.x * 9.0 + h * 6.0) * 0.4), 3.0));
    if (p_kind == 5) { float ember = gl(v - 0.035, 0.022); c = mix(p_color * (0.5 + h), vec3(0.3), step(0.62, n2) * 0.4);
        c = mix(c, p_color2 * (1.2 + 0.4 * sin(u_time * 7.0 + h * 30.0)), sat(ember * (0.5 + h))); light = 1.0; }
    if (p_kind == 6) { float a = fbm(rot(0.9) * p * vec2(160.0, 14.0)), b = fbm(rot(-0.5) * p * vec2(14.0, 160.0)); h = max(a, b);
        c = mix(p_color, p_color2, sat(h * 2.2 - 0.9)); light = 1.0 + step(0.985, hash21(floor(p * 260.0))) * (0.5 + 0.5 * sin(u_time * 3.0 + n2 * 60.0)); m *= sat(h * 1.7 - 0.15); }
    if (p_kind == 7) { float g = fbm(p * 14.0 + vec2(0.0, -u_time * 0.05)), gx = fbm((p + vec2(0.004, 0.006)) * 14.0 + vec2(0.0, -u_time * 0.05)); m *= smoothstep(0.32, 0.45, g);
        c = mix(p_color, p_color2, sat((g - gx) * 14.0)) + pow(sat((g - gx) * 16.0), 4.0) * 0.7; light = 1.0; }
    if (p_kind == 8) { vec3 w = voronoi(p * 34.0 + n2 * 1.5, 0.0); float bump = 1.0 - w.x; float hole = smoothstep(0.22, 0.1, w.x);
        c = mix(p_color, p_color2, sat(bump * 1.4 - 0.4 + w.z * 0.3)) * (1.0 - hole * 0.55); light = 0.75 + bump * 0.55; }
    if (p_kind == 9) { vec3 w = voronoi(p * 20.0, 0.0); float facet = hash11(w.z * 57.0);
        c = mix(p_color, p_color2, facet) + pow(sat(sin(facet * 40.0 + u_time * 2.5 + w.x * 5.0)), 16.0) * 0.8; light = 0.8 + 0.5 * sat(w.y - w.x); m *= 0.92; }
    col *= 1.0 - 0.35 * smoothstep(-0.04, 0.02, v) * (1.0 - m);
    return mix(col, c * light * (0.65 + 0.55 * luma(col)) , m * 0.97);
}
