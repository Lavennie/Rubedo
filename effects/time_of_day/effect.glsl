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
    vec3 col = tex(uv); float l = luma(col);
    float night = p_time == 6 ? 0.12 : p_time == 7 ? 0.65 : p_time >= 3 ? float(p_time - 2) / 3.0 : 0.0;
    float sky = smoothstep(p_horizon + 0.05, p_horizon - 0.25, uv.y) * smoothstep(0.02, 0.2, col.b - col.r * 0.6 + l * 0.3 - 0.15);
    vec3 tint = mix(p_color2 * 1.1 + 0.08, p_color, smoothstep(0.05, 0.85, l));
    vec3 graded = col * mix(vec3(1.0), tint * 1.35, 0.8);
    graded = mix(graded, p_color2 * (0.25 + l * 1.3), night * 0.55);
    graded *= 1.0 - night * 0.38;
    vec3 skyc = mix(p_color2, p_color, pow(sat(uv.y / max(p_horizon, 0.05)), 2.2));
    graded = mix(graded, skyc * (0.6 + 0.55 * l) , sky * 0.85);
    float warm = smoothstep(0.55, 0.9, l) * smoothstep(0.02, 0.2, col.r - col.b);       // lamps and windows
    graded = mix(graded, col * vec3(1.15, 1.05, 0.85), warm * p_lights * night);
    vec2 p = uv * vec2(aspect(), 1.0);
    if (night > 0.0 && p_stars > 0.0) {
        vec2 g = p * 55.0, id = floor(g); vec2 h = hash22(id);
        float star = gl(length(fract(g) - 0.15 - 0.7 * h), 0.07) * step(0.93, hash21(id + 3.0));
        graded += star * (0.6 + 0.4 * sin(u_time * (1.0 + 4.0 * h.x) + h.y * 20.0)) * sky * p_stars * sat(night * 1.5);
    }
    vec2 d = p - vec2(p_sun_x * aspect(), p_sun_y); float r = length(d);
    if (p_time == 6) graded = mix(graded, vec3(luma(graded)), 0.55);
    if (p_moon > 0.0 && p_time != 6) {
        if (p_time >= 4) {
            float R = 0.055 * p_moon, disc = ink(r - R);
            vec3 moon = (p_time == 7 ? vec3(1.0, 0.38, 0.26) : vec3(0.93, 0.95, 1.0)) * (0.82 + 0.25 * fbm(d / R * 2.2 + 3.0));
            graded = screen(graded, p_color * gl(r, R * 3.5) * 0.45);
            graded = mix(graded, moon, disc * (p_time == 5 ? 0.0 : 1.0));
        } else graded = screen(graded, (p_color * gl(r, 0.22 * p_moon) * 0.75 + vec3(1.0, 0.95, 0.8) * gl(r, 0.05 * p_moon)) * (p_time == 3 ? 0.25 : 1.0));
    }
    return mix(col, graded, p_amount);
}
