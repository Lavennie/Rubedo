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
    float t = t_speed, m;
    if (u_has_field == 1) m = energy(uv, 0.0);
    else m = smoothstep(p_radius, p_radius * 0.85, length(rel(uv, vec2(p_center_x, p_center_y))));
    vec3 base = tex(uv);
    float band = floor(uv.y * 34.0), jump = step(0.93, hash21(vec2(band, floor(t * 11.0))));
    vec2 q = uv + vec2(jump * (hash11(band + floor(t * 7.0)) - 0.5) * 0.05 * p_glitches, 0.0);
    float split = 0.0035 * (1.0 + jump * 4.0) * p_glitches;
    vec3 c = vec3(src(q + vec2(split, 0.0)).r, src(q).g, src(q - vec2(split, 0.0)).b);
    vec2 px = vec2(2.0 * u_scale) / u_res;
    float edge = abs(luma(src(q + vec2(px.x, 0.0))) - luma(src(q - vec2(px.x, 0.0)))) + abs(luma(src(q + vec2(0.0, px.y))) - luma(src(q - vec2(0.0, px.y))));
    float l = luma(c);
    float scan = 1.0 - 0.45 * p_lines * (0.5 + 0.5 * sin(uv.y * 520.0 - t * 14.0));
    float roll = gl(fract(uv.y * 0.9 - t * 0.35) - 0.5, 0.05);
    vec3 holo = p_color * (0.18 + l * 0.95 + edge * 2.2 + roll * 0.5) * scan + vec3(edge) * 0.6;
    holo *= 0.92 + 0.08 * hash11(floor(t * 24.0));
    holo = mix(holo, screen(base * 0.6, holo), p_see_through);
    vec3 col = mix(base, holo, sat(m * p_amount));
    float foot = p_center_y + min(p_radius, 0.5) * 0.95; vec2 d = rel(uv, vec2(p_center_x, foot));
    if (p_beam > 0.0 && d.y < 0.02) {
        float w = 0.03 + max(-d.y, 0.0) * min(p_radius, 0.6) * 1.1;
        col = screen(col, p_color * smoothstep(w, w * 0.4, abs(d.x)) * sat(1.0 + d.y * 1.5) * p_beam * 0.22 * (0.8 + 0.2 * noise(vec2(d.x * 90.0, t * 3.0))));
    }
    col = screen(col, p_color * gl(length(d * vec2(1.0, 5.0)), min(p_radius, 0.5) * 0.45) * p_beam * 0.8 * step(p_radius, 0.9));
    return col;
}
