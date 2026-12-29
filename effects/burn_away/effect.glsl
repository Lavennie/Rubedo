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
    vec2 p = uv * vec2(aspect(), 1.0), c = vec2(p_center_x * aspect(), p_center_y);
    float k = sat((u_time - p_start) / p_duration);
    float far = length(max(c, vec2(aspect(), 1.0) - c));
    float n = fbm(p * 6.0) - 0.5, n2 = fbm(p * 19.0 + 4.0) - 0.5;
    float dist = length(p - c) + (n * 0.55 + n2 * 0.15) * p_ragged;
    if (u_has_field == 1) dist = (1.0 - energy(uv, 0.0)) * far + (n * 0.55 + n2 * 0.15) * p_ragged;
    float front = p_radius + k * (far + 0.45) - 0.32 * p_ragged * (1.0 - sat(k * 6.0));
    if (u_time < p_start && p_radius <= 0.0) return tex(uv);
    float d = dist - front;                       // below zero: gone
    vec3 col = tex(uv);
    float scorch = 0.02 + 0.2 * p_char;
    col = mix(col, col * vec3(0.62, 0.4, 0.22), smoothstep(scorch, scorch * 0.3, d));
    col = mix(col, vec3(0.045, 0.02, 0.012) * (1.0 + n2 * 3.0), smoothstep(scorch * 0.42, 0.008, d));
    float burning = step(0.001, k) * sat((1.0 - k) * 8.0);
    float flick = 0.6 + 0.9 * noise(p * 40.0 + vec2(0.0, u_time * 5.0));
    col = screen(col, mix(p_color, vec3(1.0, 0.9, 0.5), gl(d, 0.004)) * gl(d - 0.004, 0.009) * flick * burning);
    vec3 gone = p_behind == 0 ? vec3(0.0) : p_behind == 1 ? p_back : vec3(1.0);
    col = mix(col, gone, sat(-d * u_res.y + 0.5));
    col = screen(col, p_color * gl(d, 0.035) * 0.35 * burning * flick);
    float above = dist - front;
    float smoke = fbm(p * vec2(5.0, 3.5) + vec2(0.0, u_time * 0.9));
    float below_front = length(p + vec2(0.0, 0.09) - c) + (fbm((p + vec2(0.0, 0.09)) * 6.0) - 0.5) * 0.55 * p_ragged - front;
    col = mix(col, vec3(0.45, 0.42, 0.4), sat(gl(below_front, 0.07) * (smoke * 2.4 - 0.9)) * p_smoke_ * burning);
    for (int layer = 0; layer < 2; layer++) {
        float fl = float(layer), sc = 24.0 + fl * 16.0;
        vec2 q = p * sc; q.y += u_time * (2.2 + fl); q.x += sin(u_time * 2.0 + q.y * 0.6 + fl) * 0.45;
        vec2 h = hash22(floor(q) + fl * 9.0);
        float e = gl(length(fract(q) - 0.25 - 0.5 * h), 0.08) * step(0.72, hash21(floor(q) + 3.0 + fl));
        col = screen(col, p_color * e * gl(above - 0.03, 0.09) * p_sparks * burning * 1.8);
    }
    return col;
}
