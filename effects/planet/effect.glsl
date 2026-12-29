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
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)) / p_radius; float r = length(d), px = 1.5 / (p_radius * u_res.y);
    float la = radians(p_light); vec3 l = normalize(vec3(cos(la), sin(la), 0.55));
    vec3 light = vec3(0.0); float cover = 0.0;
    if (r < 1.0 + px) {
        float z = sqrt(max(0.0, 1.0 - r * r)); vec3 n = vec3(d, z);
        vec2 s = vec2(atan(n.x, n.z) / TAU + t_spin, asin(clamp(n.y, -1.0, 1.0)) / PI);
        vec3 q = vec3(cos(s.x * TAU) * 2.5, s.y * 8.0, sin(s.x * TAU) * 2.5);
        float f = fbm3(q), col;
        vec3 surf;
        if (p_kind == 0) surf = mix(p_color, p_color2, 0.5 + 0.5 * sin(s.y * 34.0 + f * 7.0)) * (0.85 + 0.3 * f);
        else if (p_kind == 1) surf = mix(p_color * 0.6, p_color2, smoothstep(0.35, 0.7, f));
        else if (p_kind == 2) surf = mix(mix(p_color, p_color2, smoothstep(0.52, 0.56, f)), vec3(1.0), smoothstep(0.55, 0.8, fbm3(q * 1.7 + 4.0)));
        else if (p_kind == 3) { vec3 v = voronoi(vec2(s.x * 24.0, s.y * 12.0), 0.0); surf = p_color2 * (0.6 + 0.4 * f) * (1.0 - 0.3 * sat((0.35 - v.x) * 8.0)); }
        else surf = mix(p_color * 0.25, p_color2 * 1.4, pow(sat(1.0 - abs(f - 0.5) * 6.0), 2.0));
        float lit = max(0.0, dot(n, l));
        light = surf * (0.06 + lit) + p_color2 * pow(1.0 - z, 3.0) * lit * 0.6;
        if (p_kind == 4) light = max(light, p_color2 * pow(sat(1.0 - abs(f - 0.5) * 8.0), 2.0));
        cover = sat((1.0 - r) / px + 0.5); light *= cover;
    }
    light += p_color2 * exp(-max(0.0, r - 1.0) * 14.0) * 0.25 * step(1.0, r);
    if (p_rings > 0.0) {
        vec2 q = rot(-0.35) * d; q.y *= 3.4; float rr = length(q);
        float band = smoothstep(1.3, 1.36, rr) * smoothstep(2.3, 2.15, rr) * (0.45 + 0.55 * noise(vec2(rr * 26.0, 0.0)));
        if (r > 1.0 || (rot(-0.35) * d).y > 0.0) { float a = band * p_rings; light = light * (1.0 - a) + p_ring_color * a * 0.9; cover = max(cover, a); }
    }
    return combine(uv, light, cover);
}
