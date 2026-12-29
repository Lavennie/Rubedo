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
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c); float r = max(length(d), 1e-4), R = p_radius;
    if (p_type == 1) {                                  // white hole: everything is pushed out in a burst of light
        vec2 out_ = d * (1.0 + p_pull * R * R * 1.8 / (r * r + R * R * 0.6));
        float a = atan(d.y, d.x), x = r / R, spin = t_spin * 2.0;
        float rays = pow(anoise(a + spin * 0.15, 11.0, x * 0.7 - u_time * 1.6), 3.0) * 1.8 + pow(anoise(a - x * 0.6 - spin, 4.0, x * 2.0 - u_time * 2.4), 2.0);
        float core = smoothstep(1.08, 0.82, x), halo = exp(-max(x - 1.0, 0.0) * 1.7);
        vec3 light = p_color * (halo * (0.45 + rays) + rays * exp(-x * 0.35) * 0.3) * p_disk;
        light += mix(p_color, vec3(1.0), 0.6) * exp(-abs(x - 1.06) * 16.0) * p_disk;
        for (int i = 0; i < 40; i++) { float fi = float(i), life = fract(hash11(fi) + u_time * (0.35 + 0.3 * hash11(fi + 2.0))), an = hash11(fi + 5.0) * TAU + life * 1.2;
            vec2 at = vec2(cos(an), sin(an)) * R * (1.0 + life * 4.5); light += mix(p_color, vec3(1.0), 0.4) * exp(-dot(d - at, d - at) / (R * R * 0.004)) * (1.0 - life); }
        vec3 col = src(unrel(out_, c)) * (1.0 - p_darken);
        col = screen(col, light);
        return mix(tex(uv), mix(col, vec3(1.0), core), p_opacity);
    }
    if (p_type == 2) {                                  // wormhole: a window into a swirling tunnel
        float x = r / R, a = atan(d.y, d.x);
        vec2 bent_ = d * (1.0 - p_pull * R * R * 1.4 / (r * r + R * R * 0.6));
        vec3 col = src(unrel(bent_, c)) * (1.0 - p_darken * smoothstep(1.0, 1.4, x));
        float depth = 0.45 / max(x, 0.06), twist = a + depth * 1.3 + t_spin * 2.0;
        vec3 inside = src(vec2(0.5) + vec2(cos(twist), sin(twist)) * fract(depth * 0.45 + u_time * 0.25) * 0.45).brg * 0.7;
        inside += p_color * (pow(anoise(twist, 4.0, depth * 2.5 - u_time * 2.0), 3.0) * 2.0) * p_disk;
        inside *= smoothstep(0.05, 0.5, x); inside += vec3(1.0) * exp(-x * x * 30.0) * 0.8;
        col = mix(col, inside, smoothstep(1.03, 0.95, x));
        col = screen(col, p_color * (exp(-abs(x - 1.0) * 9.0) * 1.2 + exp(-abs(x - 1.0) * 2.5) * 0.35) * (0.7 + 0.6 * anoise(a - t_spin * 4.0, 6.0, x)) * p_disk);
        return mix(tex(uv), col, p_opacity);
    }
    vec2 bent = d * (1.0 - p_pull * R * R * 2.2 / (r * r + R * R * 0.4));
    vec3 col = src(unrel(bent, c)) * (1.0 - p_darken) * smoothstep(R * 0.96, R * 1.04, r);
    vec2 q = rot(0.25) * d; q.y *= 3.2; float rr = length(q) / R, a = atan(q.y, q.x);
    float swirl = anoise(a - t_spin * 3.0 + rr * 1.3, 3.0, rr * 5.0) * 0.7 + anoise(a - t_spin * 2.5, 8.0, rr * 14.0) * 0.3;
    float band = smoothstep(1.15, 1.6, rr) * exp(-max(0.0, rr - 1.6) * 1.3);
    float front = (rot(0.25) * d).y > 0.0 || r > R * 1.02 ? 1.0 : 0.0;
    vec3 light = p_color * band * (0.35 + 1.5 * swirl) * p_disk * front;
    light += mix(p_color, vec3(1.0), 0.5) * exp(-abs(r - R * 1.09) / (R * 0.05)) * 0.9 * p_disk;
    return mix(col, screen(col, light), p_opacity);
}
