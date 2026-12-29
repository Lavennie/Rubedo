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
    vec2 p = rel(uv, vec2(p_center_x, p_center_y)); vec2 size = vec2(p_radius * p_wide, p_radius);
    vec2 q = p / size; vec3 col = tex(uv); float px = 1.0 / u_res.y;
    float box = max(abs(p.x) - size.x, abs(p.y) - size.y), oval = (length(q) - 1.0) * min(size.x, size.y);
    if (p_style == 0) { float c = p_radius * 0.22 * p_strength_; vec2 s = (floor(p / c) + 0.5) * c; vec3 b = vec3(0.0);
        for (int i = 0; i < 9; i++) b += src(unrel(s + (vec2(i % 3, i / 3) - 1.0) * c * 0.3, vec2(p_center_x, p_center_y)));
        return mix(col, b / 9.0, ink(box)); }
    if (p_style == 1) { vec3 b = vec3(0.0); float R = p_radius * 0.45 * p_strength_;
        for (int i = 0; i < 48; i++) { float a = float(i) * 2.39996, r = sqrt((float(i) + 0.5) / 48.0); b += src(uv + vec2(cos(a) / aspect(), sin(a)) * r * R); }
        return mix(col, b / 48.0, smoothstep(0.02, -0.02, oval)); }
    if (p_style == 2) return mix(col, p_color, ink(max(abs(p.x) - size.x, abs(p.y) - size.y * 0.45)));
    if (p_style == 3) {
        float jit = floor(u_time * 8.0); vec2 prev = vec2(-1.0, 0.0); float d = 9.0;
        for (int i = 1; i <= 40; i++) { float s = float(i) / 40.0;
            vec2 at = vec2(-1.0 + 2.0 * s + (hash11(float(i) + jit) - 0.5) * 0.35, ((i % 2) * 2 - 1) * (0.55 + 0.45 * hash11(float(i) * 3.0 + jit)) * sqrt(max(0.05, 1.0 - pow(2.0 * s - 1.0, 2.0))));
            d = min(d, seg(p, prev * size, at * size)); prev = at; }
        return mix(col, p_color, ink(d - p_radius * 0.11 * p_strength_));
    }
    if (p_style == 4) {
        vec2 z = p / p_radius; float r = length(z);
        col = mix(col, vec3(0.1), ink((r - 1.08) * p_radius));
        col = mix(col, vec3(1.0, 0.82, 0.15) * (1.08 - 0.25 * sat(z.y * 0.6 + 0.3)), ink((r - 1.0) * p_radius));
        for (int i = -1; i <= 1; i += 2) { vec2 e = z - vec2(float(i) * 0.36, -0.22); col = mix(col, vec3(0.2, 0.1, 0.05), ink((abs(length(e * vec2(1.0, 0.8)) - 0.16) - 0.06 + step(0.04, e.y)) * p_radius)); }
        float mouth = max(length(z - vec2(0.0, 0.14)) - 0.56, 0.26 - z.y);
        return mix(col, vec3(0.35, 0.06, 0.05), ink(mouth * p_radius));
    }
    if (p_style == 6) { float r = length(q); float a = (1.0 - sat(r)) * 9.0 * p_strength_; vec2 d = rot(a) * p; 
        return mix(col, src(unrel(d, vec2(p_center_x, p_center_y))), sat((1.0 - r) * 8.0)); }
    if (p_style == 7) { float d = sd_heart(p / (p_radius * 1.1) * (1.0 + 0.06 * sin(u_time * 6.0))) * p_radius;
        col = mix(col, vec3(1.0), ink(d - 0.012)); return mix(col, p_color.r + p_color.g + p_color.b < 0.1 ? vec3(0.95, 0.15, 0.35) : p_color, ink(d)); }
    if (p_style == 8) { for (int i = 0; i < 26; i++) { float f = float(i); vec2 at = (hash22(vec2(f, 7.0)) * 2.0 - 1.0) * size * 0.85;
            vec3 sp = sprite(i % 3 == 0 ? 6 : 5, rot(f + sin(u_time + f) * 0.15) * (p - at) / (p_radius * 0.48), 1.5 / (p_radius * 0.48 * u_res.y), hash11(f), u_time);
            vec3 petal = i % 3 == 0 ? vec3(1.0) : mix(vec3(1.0, 0.55, 0.72), vec3(1.0, 0.82, 0.88), hash11(f + 2.0));
            col = mix(col, mix(petal, vec3(1.0, 0.8, 0.2), sp.y) * sp.z, sp.x); }
        return col; }
    if (p_style == 9) { float row = floor(q.y * 7.0), h = hash11(row + floor(u_time * 9.0) * 13.0);
        if (box > (h - 0.5) * size.x * 0.5) return col;
        vec2 o = vec2((h - 0.5) * 0.25 * p_strength_, 0.0); vec3 g = vec3(src(uv + o + vec2(0.02, 0.0)).r, src(uv + o).g, src(uv + o - vec2(0.02, 0.0)).b);
        return h > 0.72 ? vec3(step(0.5, hash21(floor(p * vec2(60.0, 130.0))))) : floor(g * 3.0) / 3.0; }
    vec3 v = voronoi(p / (p_radius * 0.25 * p_strength_), 0.0);
    vec3 b = src(uv + (hash22(vec2(v.z * 91.0)) - 0.5) * p_radius * 0.6);
    b += sat(1.0 - (v.y - v.x) * 8.0) * 0.2;
    return mix(col, b, smoothstep(0.015, -0.015, oval));
}
