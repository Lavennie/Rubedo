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
    vec3 col = tex(uv), hsv = rgb2hsv(col); vec2 p = uv * vec2(aspect(), 1.0);
    float width = 0.09 + p_range * 0.16;
    float plant = smoothstep(width + 0.06, width, abs(hsv.x - 0.27)) * smoothstep(0.08, 0.25, hsv.y) * smoothstep(0.03, 0.12, hsv.z);
    float n = smoothstep(0.35, 0.65, fbm(p * 7.0));
    vec3 to_ = mix(p_color, p_color2, n * p_patches);
    float detail = luma(col) / max(luma(vec3(0.3, 0.55, 0.2)), 0.01);
    vec3 changed = sat(to_ * (0.25 + 0.75 * detail) );
    if (p_season == 1) changed = mix(p_color2, p_color, sat(detail * 0.8 + fbm(p * 30.0) * 0.4 - 0.1));
    vec3 outc = mix(col, changed, plant * p_amount);
    vec3 air = p_season == 1 ? vec3(0.82, 0.88, 1.0) : p_season == 0 ? vec3(1.0, 0.8, 0.55) : p_season == 2 ? vec3(1.0, 0.94, 0.95) : p_season == 3 ? vec3(1.0, 0.9, 0.65) : vec3(0.7, 0.6, 1.0);
    outc = mix(outc, outc * air + (p_season == 1 ? 0.1 : 0.02), p_air * p_amount);
    for (int layer = 0; layer < 3; layer++) {
        float fl = float(layer), sc = 7.0 + fl * 5.0;
        vec2 q = p * sc; q.y -= u_time * (0.9 - fl * 0.18) * (p_season == 3 ? 0.3 : 1.0); q.x += sin(u_time * 0.7 + q.y * 0.8 + fl) * 0.5;
        vec2 id = floor(q), h = hash22(id + fl * 19.0);
        if (hash21(id + fl * 3.0) > p_fall * 0.16) continue;
        vec2 e = rot(u_time * (h.x - 0.5) * 4.0 + h.y * 6.0) * (fract(q) - 0.3 - 0.4 * h);
        float s = 0.13 - fl * 0.02, d;
        if (p_season == 1 || p_season == 3) d = length(e) - s * (p_season == 3 ? 0.3 : 0.55);
        else { e.x *= 1.0 + abs(sin(u_time * 3.0 + h.x * 9.0)); d = max(length(e - vec2(0.0, s * 0.6)), length(e + vec2(0.0, s * 0.6))) - s; }
        float a = sat(0.5 - d * u_res.y / sc) * p_amount;
        outc = mix(outc, p_season == 1 ? vec3(1.0) : mix(p_color, p_color2, step(0.5, h.x)) * (0.9 + 0.3 * h.y), a);
    }
    return outc;
}
