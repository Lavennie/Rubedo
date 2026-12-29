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
    vec2 A = vec2(p_x1 * aspect(), p_y1), B = vec2(p_x2 * aspect(), p_y2), p = uv * vec2(aspect(), 1.0);
    vec2 ab = B - A; float L = max(length(ab), 0.01); vec2 dir = ab / L, n = vec2(-dir.y, dir.x);
    float k = p_ignite > 0.0 ? sat(u_time / p_ignite) : 1.0; k = 1.0 - pow(1.0 - k, 2.0);
    float along = dot(p - A, dir), y = dot(p - A, n), len = L * k;
    float wild = p_blade == 5 ? (fbm(vec2(along * 40.0 - u_time * 20.0, u_time * 7.0)) - 0.5) * 0.018 * sat(along * 20.0) : 0.0;
    float hum = 1.0 + 0.07 * p_hum * sin(u_time * 47.0) + 0.1 * p_hum * (noise(vec2(u_time * 18.0, 3.0)) - 0.5);
    float d = length(vec2(y + wild, along - clamp(along, 0.0, len)));
    float w = 0.0095 * p_width;
    vec3 col = tex(uv);
    if (k > 0.001) {
        float wide = length(vec2(y, along - clamp(along, 0.0, len)));
        col *= 1.0 + p_color * gl(wide, 0.28) * p_light * 0.9 * k;
        col = screen(col, p_color * (gl(d, w * 4.5 * hum) * 0.9 + gl(d, w * 1.8) * 0.9 + gl(wide, 0.09) * 0.25 * p_light));
        col = mix(col, mix(p_color, vec3(1.0), 0.88), sat((w * hum - d) * u_res.y * 0.6 + 0.5));
    }
    if (p_hilt != 0) {
        float H = 0.11 * sqrt(p_width);
        float box = max(abs(y) - w * 1.5, abs(along + H * 0.5) - H * 0.5);
        float grip = step(0.45, fract(along / (H * 0.16)));
        vec3 metal = vec3(0.34, 0.35, 0.38) * (1.5 - 1.3 * abs(y / (w * 1.5) + 0.3)) * (0.6 + 0.4 * grip);
        col = mix(col, metal + p_color * gl(along, 0.02) * 0.5, ink(box));
        col = mix(col, vec3(0.75, 0.76, 0.8), ink(max(abs(y) - w * 2.0, abs(along) - 0.006)));
    }
    return col;
}
