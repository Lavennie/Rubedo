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

vec3 combine(vec2 uv, vec3 light, float cover) {
    vec3 c = tex(uv) * (1.0 - p_darken);
    light *= p_opacity; cover = sat(cover) * p_opacity;
    if (p_blend == 4) return c * sat(vec3(1.0 - cover) + light);                                   // tint
    if (p_blend == 5) return mix(c, overlay(c, sat(light / max(cover, 0.05))), cover);
    if (p_blend == 6) return abs(c - sat(light));
    if (p_blend == 7) return c + light * smoothstep(0.3, 0.75, luma(tex(uv)));
    if (p_blend == 0) return screen(c, light);
    if (p_blend == 1) return c + light;
    if (p_blend == 2) return c * (1.0 - cover) + light;
    return c + light * (1.0 - smoothstep(0.15, 0.6, luma(tex(uv))));
}

vec3 effect(vec2 uv) {
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)) / p_radius;
    if (d.y < 0.0) d.y /= 1.0 + p_height * 0.6;
    d.x *= 1.25;
    float r = length(d), a = atan(d.y, d.x), t = t_speed;
    float n = fbm3(vec3(d.x * 3.0, d.y * 2.0 + t * 3.0, t * 0.7)), tongue = afbm(a, 6.0, r * 2.0 - t * 3.0);
    float shell = r - 1.0 - (tongue - 0.5) * 0.9 * p_height - (n - 0.5) * 0.4;
    float body = smoothstep(0.25, -0.1, shell) * smoothstep(0.3, 1.05, r + (n - 0.5) * 0.5);
    body = mix(smoothstep(0.25, -0.1, shell), body, p_hollow);
    if (u_has_field == 1) { float e = texture(u_field, uv + vec2((n - 0.5) * 0.05, (tongue - 0.3) * 0.09 * p_height)).b; body = sat(e * 1.4) * (0.4 + tongue); shell = 0.6 - e; }
    float rim = gl(shell, 0.09);
    vec3 col = p_color;
    if (p_style == 3) col = hsv2rgb(vec3(a / TAU + t * 0.2 + r * 0.15, 0.75, 1.0));
    float amount = body, edge = rim;
    if (p_style == 0) { amount *= 0.35 + 1.1 * smoothstep(0.45, 0.7, tongue); }
    if (p_style == 1) { amount = gl(r - 1.0, 0.45) * (0.8 + 0.2 * sin(t * 4.0)); edge = gl(r - 0.95, 0.08) * 0.5; }
    vec3 light = (col * amount + mix(col, p_color2, 0.7) * edge * 0.8) * p_intensity;
    if (p_style == 2) { float m = sat(amount * (n * 2.0) * p_intensity); vec3 base = tex(uv) * (1.0 - p_darken);
        return mix(base, p_color * 0.12 + p_color * edge * 0.6, m * p_opacity); }
    return combine(uv, light, max(amount, edge));
}
