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
    vec2 p = uv * vec2(aspect(), 1.0); float t = t_speed;
    float beat = p_beat > 0.0 ? u_time * p_beat / 60.0 : 0.0, pulse = p_beat > 0.0 ? 0.35 + 0.65 * exp(-fract(beat) * 4.0) : 1.0;
    vec3 light = vec3(0.0);
    float smoke = 1.0 - p_haze + p_haze * 2.0 * fbm(p * 4.0 + vec2(t * 0.4, -t * 0.25));
    for (int i = 0; i < p_count; i++) {
        float f = float(i), x = (f + 0.5) / float(p_count) * aspect();
        for (int side = 0; side < 2; side++) {
            if ((side == 0 && p_from_ == 1) || (side == 1 && p_from_ == 0)) continue;
            vec2 o = vec2(x, side == 0 ? -0.04 : 1.04); vec2 d = p - o; if (side == 1) d.y = -d.y;
            float aim = sin(t * (1.1 + 0.35 * hash11(f + float(side) * 9.0)) + f * 2.1 + float(side) * 3.0) * 0.7 + (aspect() * 0.5 - x) * 0.25;
            float a = atan(d.x, d.y) - aim, r = length(d);
            float wide = 0.07 * p_width * (1.0 + 0.012 / max(r, 0.012));
            float beam = gl(a, wide) * (1.0 - smoothstep(0.55, 1.5, r)) + gl(a, wide * 2.6) * 0.18 * (1.0 - smoothstep(0.3, 1.2, r));
            vec3 c = p_colors == 2 ? p_color : p_colors == 1 ? ((i + side) % 2 == 0 ? p_color : p_color2) : hsv2rgb(vec3(fract(f / float(p_count) + floor(beat) * 0.21 + float(side) * 0.5), 0.8, 1.0));
            light += c * beam * smoke * 0.55 + (c + 0.4) * gl(r - 0.045, 0.02) * 0.9;
        }
    }
    vec3 col = tex(uv) * (1.0 - p_dark * 0.75);
    col *= 1.0 + light * 0.9 * p_intensity;
    return screen(col, light * p_intensity * pulse);
}
