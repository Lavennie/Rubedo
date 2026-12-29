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

vec2 proj(vec3 v, out float z) {
    float a = t_spin * TAU, b = radians(p_tilt);
    v.xz = rot(a) * v.xz; v.yz = rot(b) * v.yz; z = v.z;
    return v.xy * 3.2 / (3.2 + v.z);
}
vec3 effect(vec2 uv) {
    vec2 q = rel(uv, vec2(p_center_x, p_center_y)) / p_radius; vec3 col = tex(uv);
    if (dot(q, q) > 4.0) return col;
    float w = 0.0022 * p_width / p_radius; vec3 light = vec3(0.0); float cov = 0.0;
    vec3 V[24]; int nv = 0; float len = 0.0;
    if (p_shape == 0) { for (int i = 0; i < 8; i++) V[i] = vec3((i & 1) * 2 - 1, (i & 2) - 1, (i & 4) / 2 - 1) * 0.62; nv = 8; len = 1.24; }
    else if (p_shape == 1) { V[0] = vec3(1, 1, 1) * 0.68; V[1] = vec3(1, -1, -1) * 0.68; V[2] = vec3(-1, 1, -1) * 0.68; V[3] = vec3(-1, -1, 1) * 0.68; nv = 4; len = 1.923; }
    else if (p_shape == 2) { for (int i = 0; i < 6; i++) { vec3 v = vec3(0.0); v[i / 2] = (i % 2 == 0) ? 1.1 : -1.1; V[i] = v; } nv = 6; len = 1.556; }
    else if (p_shape == 3) { float f = 1.618;
        for (int i = 0; i < 4; i++) { float a = (i & 1) != 0 ? 1.0 : -1.0, b = (i & 2) != 0 ? f : -f; V[i] = vec3(0, a, b) * 0.57; V[i + 4] = vec3(a, b, 0) * 0.57; V[i + 8] = vec3(b, 0, a) * 0.57; } nv = 12; len = 1.14; }
    else if (p_shape == 4) { for (int i = 0; i < 16; i++) { vec4 v = vec4((i & 1) * 2 - 1, (i & 2) - 1, (i & 4) / 2 - 1, (i & 8) / 4 - 1);
            float a = t_spin * TAU * 0.7; v.xw = rot(a) * v.xw; v.yz = rot(a * 0.4) * v.yz; V[i] = v.xyz * 1.5 / (2.8 - v.w); } nv = 16; }
    if (p_shape <= 4) {
        for (int i = 0; i < nv; i++) {
            float zi; vec2 a = proj(V[i], zi);
            for (int j = i + 1; j < nv; j++) {
                int x = i ^ j;
                if (p_shape == 4 ? (x & (x - 1)) != 0 : abs(distance(V[i], V[j]) - len) > 0.05) continue;
                float zj; vec2 b = proj(V[j], zj);
                float depth = 0.72 - 0.25 * (zi + zj);
                float d = seg(q, a, b);
                cov = max(cov, sat((w - d) * p_radius * u_res.y + 0.5) * depth);
                light += p_color * gl(d, w * 4.0) * 0.3 * depth;
            }
            float r = length(q - a);
            cov = max(cov, sat((w * 2.6 * p_faces - r) * p_radius * u_res.y + 0.5) * step(0.001, p_faces) * (0.75 - 0.25 * zi));
            light += p_color * gl(r, w * 9.0) * 0.45 * p_faces;
        }
    } else {
        for (int ring = 0; ring < 24; ring++) {
            bool meridian = ring < 12; float f = float(meridian ? ring : ring - 12) / 12.0;
            float z0; vec2 a = vec2(0.0);
            for (int i = 0; i <= 28; i++) {
                float s = float(i) / 28.0 * TAU; vec3 v;
                if (p_shape == 5) { if (meridian) { float m = f * PI; v = vec3(cos(s) * cos(m), sin(s), cos(s) * sin(m)); } else { float la = (f - 0.5) * PI * 0.92 + 0.13; v = vec3(cos(la) * cos(s), sin(la), cos(la) * sin(s)); } }
                else { float u = meridian ? f * TAU : s, vv = meridian ? s : f * TAU; v = vec3((0.82 + 0.34 * cos(vv)) * cos(u), 0.34 * sin(vv), (0.82 + 0.34 * cos(vv)) * sin(u)); }
                float z; vec2 b = proj(v, z);
                if (i > 0) { float depth = 0.62 - 0.38 * z, d = seg(q, a, b);
                    cov = max(cov, sat((w * 0.6 - d) * p_radius * u_res.y + 0.5) * depth);
                    light = max(light, p_color * gl(d, w * 3.5) * 0.4 * depth); }
                a = b;
            }
        }
    }
    col = screen(col, light * p_glow_amount);
    return mix(col, mix(p_color, vec3(1.0), 0.35), sat(cov));
}
