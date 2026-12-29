vec3 effect(vec2 uv) {
    vec2 d = rel(uv, vec2(p_center_x, p_center_y)); float r = length(d), a = atan(d.y, d.x) / TAU + 0.5;
    float wob = (anoise(a * TAU, 40.0 / TAU, r * 6.0) - 0.5) * 0.04;
    float sa = (a + wob * 0.4) * float(p_shards), si = floor(sa);
    float rr = sqrt(r / p_radius + wob) * float(p_rings) + hash11(si) * 0.6, ri = floor(rr);
    float cell = hash21(vec2(mod(si, float(p_shards)), ri));
    float k = 1.0 - smoothstep(p_radius * 0.6, p_radius, r);
    vec2 o = (hash22(vec2(si, ri)) - 0.5) * p_shift * 2.0 * u_scale * k / u_res;
    vec3 c = src(uv + o) * (1.0 + (cell - 0.5) * 0.35 * k);
    float ea = min(fract(sa), 1.0 - fract(sa)) / float(p_shards) * TAU * r * u_res.y;
    float er = min(fract(rr), 1.0 - fract(rr)) / float(p_rings) * 2.0 * sqrt(max(r, 0.001) * p_radius) * u_res.y;
    float line = max(sat(1.6 * u_scale + 0.4 - ea), sat(1.2 * u_scale + 0.4 - er) * step(0.35, hash21(vec2(si + 5.0, ri))));
    return mix(c, p_color, line * p_edges * k) + p_color * exp(-r * 40.0) * p_edges;
}
