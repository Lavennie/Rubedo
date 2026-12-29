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
    vec2 p = uv * vec2(aspect(), 1.0), c = vec2(p_center_x * aspect(), p_center_y), d = p - c;
    float k = sat((u_time - p_start) / p_duration); vec3 col = tex(uv);
    if (k <= 0.0) return col;
    float r = length(d), a = atan(d.y, d.x), front = p_radius * (1.0 - pow(1.0 - k, 2.0)) * (0.7 + 0.6 * afbm(a, 3.0, 1.0));
    if (r > front) return col;
    float near = 1.0 - r / max(front, 1e-3);
    vec2 wob = vec2(noise(p * 17.0), noise(p * 17.0 + 9.0)) - 0.5 + (vec2(noise(p * 55.0), noise(p * 55.0 + 3.0)) - 0.5) * 0.35;
    float n = 11.0, ang = a / TAU * n + (noise(vec2(r * 11.0, 3.0)) - 0.5) * 0.9 * sat(r * 8.0) + (noise(vec2(r * 37.0, 8.0)) - 0.5) * 0.3;
    float radial = abs(fract(ang + 0.5) - 0.5) * r * TAU / n;
    vec3 v = voronoi(p * 9.0 * p_density + wob * 0.9, 0.0);
    float cells = (v.y - v.x) / (9.0 * p_density) * 0.5;
    float w = 0.0035 * p_width * (0.25 + near);
    float line = min(radial, cells + 0.004 * (1.0 - near) * step(0.55, v.z));
    float m = sat((w - line) * u_res.y + 0.4);
    float wide = gl(line, w * 5.0) * near;
    vec2 off = (hash22(vec2(v.z * 91.0, 4.0)) - 0.5) * 0.02 * sat(near * 3.0);
    if (p_material == 0) { col = src(uv + off); col = mix(col, vec3(0.04), sat((w * 1.6 - abs(line - w * 1.4)) * u_res.y) * 0.5); col = mix(col, vec3(0.95, 0.97, 1.0), m * 0.9); }
    else if (p_material == 1) { col = src(uv + off * 0.4) * (1.0 - wide * 0.55);
        float heat = 0.75 + 0.25 * sin(u_time * 3.0 - r * 14.0);
        col = mix(col, vec3(0.04, 0.01, 0.0), sat((w * 3.0 - line) * u_res.y)); col = screen(col, p_color * (m * 1.3 + wide * 0.5) * heat);
        col = mix(col, vec3(1.0, 0.95, 0.7), sat((w * 0.4 - line) * u_res.y) * near); }
    else if (p_material == 2) { col = mix(src(uv + off), vec3(0.65, 0.84, 1.0), 0.18 + 0.2 * fbm(p * 40.0) * near); col = mix(col, vec3(0.88, 0.96, 1.0), sat(m + wide * 0.45)); col += step(0.985, hash21(floor(p * 260.0))) * near * 0.6; }
    else { float open = sat((w * 3.5 * sat(near * 2.0) - line) * u_res.y);
        vec3 voidc = vec3(0.02, 0.0, 0.05) + p_color * fbm(p * 6.0 + u_time * 0.4) * 0.7 + step(0.993, hash21(floor(p * 200.0)));
        col = src(uv + off * 2.0); col = mix(col, voidc, open); col = screen(col, p_color * gl(line - w * 3.5 * near, w * 2.0) * 1.3); }
    return col;
}
