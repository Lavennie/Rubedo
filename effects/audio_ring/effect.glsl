vec3 combine(vec2 uv, vec3 light, float cover) {
    vec3 c = tex(uv) * (1.0 - p_darken);
    light *= p_opacity; cover = sat(cover) * p_opacity;
    if (p_blend == 1) return c + light;
    if (p_blend == 2) return c * (1.0 - cover) + light;
    if (p_blend == 3) return c + light * (1.0 - smoothstep(0.15, 0.6, luma(tex(uv))));
    if (p_blend == 4) return c * sat(vec3(1.0 - cover) + light);
    if (p_blend == 5) return mix(c, overlay(c, sat(light / max(cover, 0.05))), cover);
    if (p_blend == 6) return abs(c - sat(light));
    if (p_blend == 7) return c + light * smoothstep(0.3, 0.75, luma(tex(uv)));
    return screen(c, light);
}
float seg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; return length(pa - ba * sat(dot(pa, ba) / max(dot(ba, ba), 1e-8))); }
float gl(float d, float w) { return exp(-d * d / (w * w)); }
vec3 effect(vec2 uv) {
    vec2 q = rel(uv, vec2(p_center_x, p_center_y)); float r = length(q), turn = u_time * p_spin;
    float R = p_radius * (1.0 + 0.09 * u_beat), a = atan(q.x, -q.y) / TAU + turn * 0.25, x = abs(fract(a) * 2.0 - 1.0), reach = p_length * p_radius;
    float aa = 1.5 / u_res.y, ink = 0.0, halo = 0.0; vec3 c = mix(p_color, p_color2, x), base = tex(uv);
    if (p_style == 0) { float n = 96.0, i = floor(fract(a) * n), xi = abs((i + 0.5) / n * 2.0 - 1.0), h = reach * pow(heard_spec(xi), 1.6) + 0.006;
        float side = abs(fract(fract(a) * n) - 0.5); ink = sat((0.3 - side) * TAU * r / n * u_res.y + 0.5) * sat((r - R) / aa) * sat((R + h - r) / aa);
        halo = gl(max(0.0, r - R - h), 0.02) * sat((r - R) / aa) * 0.35; ink = max(ink, sat((0.003 - abs(r - R + 0.008)) / aa)); }
    else if (p_style == 1) { float e = R + reach * (heard_spec(x * 0.8) * 0.8 + 0.12 * sin(a * TAU * 3.0 + u_time * 2.0) * u_bass);
        ink = sat((e - r) / aa) * sat((r - R * 0.82) / aa) * (0.35 + 0.65 * sat((r - R) / max(e - R, 0.01))); halo = gl(abs(r - e), 0.015); }
    else if (p_style == 2) { for (int k = 0; k < 3; k++) { float fk = float(k), lvl = k == 0 ? u_bass : k == 1 ? u_mid : u_treble;
            float e = R * (0.55 + 0.18 * fk) + reach * lvl * pow(abs(sin((a + turn * 0.3 * fk) * TAU * (3.0 + fk))), 0.7);
            ink = max(ink, sat((0.003 - abs(r - e)) / aa + 0.3) * step(abs(r - e), 0.006)); halo += gl(r - e, 0.02) * 0.5; } }
    else if (p_style == 3) { for (int k = 0; k < 4; k++) { float fk = float(k), n = 36.0 + fk * 12.0, i = floor(fract(a) * n), xi = abs((i + 0.5) / n * 2.0 - 1.0);
            float lvl = heard_past(xi, fk * 0.12), ang = ((i + 0.5) / n - turn * 0.25) * TAU; vec2 at = vec2(sin(ang), -cos(ang)) * (R + fk * reach * 0.3 + lvl * reach * 0.5);
            float dot_ = length(q - at) - (0.003 + lvl * 0.009); ink = max(ink, sat(-dot_ / aa + 0.5)); halo += gl(max(dot_, 0.0), 0.008) * lvl * 0.5; } }
    else if (p_style == 4) { float disc = R * (1.0 + 0.04 * u_bass), spin = u_time * (0.4 + p_spin);
        if (r < disc) { float groove = 0.5 + 0.5 * sin(r * 900.0); vec3 vinyl = vec3(0.04 + 0.03 * groove) + 0.12 * pow(abs(sin(atan(q.y, q.x) + 0.7)), 12.0);
            if (r < disc * 0.6) vinyl = src(unrel(rot(-spin) * q / 0.6, vec2(p_center_x, p_center_y)));
            vinyl = mix(vinyl, vec3(0.9), sat((0.012 - r) / aa)); base = mix(base, vinyl, sat((disc - r) / aa) * p_opacity); }
        float h = disc + 0.008 + reach * pow(heard_spec(x), 1.5); ink = sat((0.004 - abs(r - h)) / aa); halo = gl(r - h, 0.025) * 0.7 * step(disc, r); }
    else if (p_style == 5) { float n = 48.0, i = floor(fract(a) * n), lvl = heard_spec(abs((i + 0.5) / n * 2.0 - 1.0));
        float side = abs(fract(fract(a) * n) - 0.5); float ray = smoothstep(0.45, 0.0, side) * smoothstep(R + reach * 2.5 * lvl + 0.02, R, r) * sat((r - R * 0.9) / aa);
        ink = ray * (0.35 + lvl); halo = gl(r - R, 0.04) * (0.4 + u_level); }
    else if (p_style == 6) { for (int k = 0; k < 6; k++) { float fk = float(k), lvl = heard_past(0.08, fk * 0.14), e = R * 0.5 + fk * reach * 0.55 + lvl * 0.03;
            float w = 0.001 + 0.006 * lvl; ink = max(ink, sat((w - abs(r - e)) / aa) * (1.0 - fk / 7.0)); halo += gl(r - e, 0.012) * lvl * (1.0 - fk / 6.0) * 0.6; } }
    else { for (int k = 0; k < 2; k++) { float e = R + reach * 0.45 * sin(a * TAU * 8.0 + u_time * 3.0 + float(k) * PI) * (0.25 + heard_spec(x));
            float d = abs(r - e); ink = max(ink, sat((0.0028 - d) / aa)); halo += gl(d, 0.012) * 0.5; if (k == 1) c = mix(c, p_color2, sat(gl(d, 0.01))); } }
    halo *= p_glow;
    vec3 light = c * (ink + halo * (1.0 - ink));
    light *= p_opacity; float cover = sat(ink) * p_opacity;
    vec3 o = base * (1.0 - p_darken);
    if (p_blend == 2) return o * (1.0 - cover) + light;
    if (p_blend == 1) return o + light;
    if (p_blend == 3) return o + light * (1.0 - smoothstep(0.15, 0.6, luma(base)));
    if (p_blend == 4) return o * sat(vec3(1.0 - cover) + light);
    if (p_blend == 5) return mix(o, overlay(o, sat(light / max(cover, 0.05))), cover);
    if (p_blend == 6) return abs(o - sat(light));
    if (p_blend == 7) return o + light * smoothstep(0.3, 0.75, luma(base));
    return screen(o, light);
}
