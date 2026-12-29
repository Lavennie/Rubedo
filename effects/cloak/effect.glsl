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
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c);
    float wob = (noise(uv * 9.0 + t_speed) - 0.5) * 0.25;
    float m, rim;
    if (u_has_field == 1) { float e = energy(uv, 0.0); m = smoothstep(0.1, 0.55, e); rim = gl(e - 0.3, 0.14); }
    else { float r = length(d) / p_radius + wob * 0.4; m = smoothstep(1.05, 0.85, r); rim = gl(r - 0.95, 0.09); }
    vec3 col = tex(uv); if (m <= 0.0 && rim < 0.01) return col;
    float k = p_fade > 0.0 ? sat(u_time / p_fade) : 1.0;
    float edgewise = k * 1.3 - fbm(uv * vec2(aspect(), 1.0) * 12.0) * 0.3;
    float gone = sat(edgewise * 4.0 - 0.2);
    float flick = step(0.93, hash11(floor(u_time * 9.0))) * p_flicker;
    // what would be behind: blend the surroundings from outside the shape
    vec3 behind = vec3(0.0); float total = 0.0;
    float R = u_has_field == 1 ? 0.22 : p_radius * 1.12;
    for (int i = 0; i < 12; i++) {
        float a = float(i) * TAU / 12.0 + 0.13; vec2 dir = vec2(cos(a), sin(a));
        vec2 at = u_has_field == 1 ? uv + dir * R / vec2(aspect(), 1.0) : unrel(dir * R + d * 0.25, c);
        float w = 1.0 / (0.02 + length(rel(at, uv)));
        w *= w; behind += src(at) * w; total += w;
    }
    behind /= total;
    vec2 bendv = vec2(noise(uv * 16.0 + t_speed * 2.0), noise(uv * 16.0 + 5.0 - t_speed * 2.0)) - 0.5;
    vec3 through = mix(behind, src(uv + bendv * 0.05 * p_bend), 0.45);
    vec3 hidden = mix(through, col, sat(p_visible + flick * 0.6));
    vec3 o = mix(col, hidden, m * gone);
    o += p_color * rim * (0.12 + 0.2 * noise(uv * 30.0 - t_speed * 3.0)) * p_shimmer * sat(k * 4.0);
    o += p_color * gl(edgewise - 0.1, 0.05) * m * p_shimmer * step(k, 0.999) * 0.8;
    return o;
}
