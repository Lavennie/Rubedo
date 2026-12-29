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
    float k = sat((u_time - p_start) / p_duration), a = radians(p_angle); vec2 wind = vec2(cos(a), sin(a));
    if (k <= 0.0) return tex(uv);
    vec2 px = uv * u_res; float cell = max(2.0, p_size * u_scale);
    vec3 col = tex(uv);
    float e = energy(uv, 1.0);
    // order in which each place breaks away: the far side along the drift goes first
    float n = fbm(uv * vec2(aspect(), 1.0) * 7.0);
    float order = sat(0.5 - dot(uv - 0.5, wind) * 0.55 + (n - 0.5) * 0.9);
    float left = order - k * 1.25 + 0.1;
    if (left < 0.0 && e > 0.3) col = p_back;
    else if (left < 0.035 && e > 0.3) col = mix(col, p_color, sat(1.0 - left / 0.035));
    // loose pieces: look back against the wind for the place each one left from
    float best = 0.0; vec3 piece = vec3(0.0);
    for (int i = 0; i < 14; i++) {
        float life = (float(i) + 0.5) / 14.0;
        vec2 from = px - wind * life * life * u_res.y * 0.45 - vec2(0.0, sin(life * 9.0 + px.x / (cell * 9.0)) * life * cell * 3.0);
        vec2 id = floor(from / cell); vec2 h = hash22(id);
        from += (h - 0.5) * cell * life * 4.0; id = floor(from / cell); h = hash22(id + 0.37);
        vec2 s = (id + 0.5) * cell / u_res;
        if (s.x < 0.0 || s.y < 0.0 || s.x > 1.0 || s.y > 1.0 || energy(s, 1.0) <= 0.3) continue;
        float o = sat(0.5 - dot(s - 0.5, wind) * 0.55 + (fbm(s * vec2(aspect(), 1.0) * 7.0) - 0.5) * 0.9);
        float age = (k * 1.25 - 0.1 - o) * 1.7;
        if (abs(age - life) > 0.09 || h.x > 1.0 - age * 0.75 || age > 1.0) continue;
        vec2 f = fract(from / cell) - 0.5;
        float shape = p_style == 1 ? step(max(abs(f.x), abs(f.y)), 0.46 * (1.0 - age * 0.5))
                    : p_style == 3 ? step(length(rot(h.y * 6.0 + age * 5.0) * f * vec2(1.0, 1.8)), 0.48)
                    : smoothstep(0.5, 0.25, length(f) + (h.y - 0.5) * 0.3 + age * 0.15);
        if (p_style == 4) { vec2 z = rot(h.y * 6.0 + age * 7.0) * f; shape = step(max(length(z - vec2(0.0, 0.28)), length(z + vec2(0.0, 0.28))), 0.5); }
        if (p_style == 5) shape = smoothstep(0.42, 0.1, length(f));
        if (p_style == 6) shape = step(sd_heart(rot((h.y - 0.5) * age * 4.0) * f * 2.3), 0.0);
        if (p_style == 7) shape = smoothstep(0.6, 0.0, length(f)) * (h.y > 0.8 ? 1.3 : 0.8);
        float amt = shape * (1.0 - age * age);
        if (amt > best) {
            best = amt; vec3 c = src(s);
            if (p_style == 0) piece = mix(mix(p_color * 1.4, c * 0.3, sat(age * 2.5)), vec3(0.25), sat(age * 1.6 - 0.8));
            else if (p_style == 1) piece = mix(c, p_color, sat(age * 1.5) * step(0.6, h.y));
            else if (p_style == 2) piece = mix(c, p_color, sat(age * 3.0)) + p_color * 0.5;
            else if (p_style == 7) piece = h.y > 0.8 ? mix(vec3(1.0, 0.85, 0.4), p_color, age) * 1.3 : mix(c * 0.4, vec3(0.2), sat(age * 2.0));
            else piece = mix(c, p_color * (0.8 + 0.4 * h.y), sat(age * 4.0));
        }
    }
    col = mix(col, piece, best);
    if (p_style == 2) col += p_color * gl(left, 0.06) * step(0.3, e) * 0.5;
    return col;
}
