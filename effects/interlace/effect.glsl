vec3 effect(vec2 uv) {
    float f = floor(t_rate), row = floor(uv.y * u_res.y / max(1.0, 2.0 * u_scale));
    vec2 q = uv; q.x += (mod(row, 2.0) * 2.0 - 1.0) * p_interlace * u_scale * (0.6 + 0.4 * hash11(f)) / u_res.x;
    float s = max(4.0, p_size * u_scale); vec2 bl = floor(uv * u_res / s);
    if (hash21(bl + f * 5.0) < p_blocks * 0.3) q += (hash22(bl + f) - 0.5) * s * 4.0 / u_res;
    vec3 c = src(q);
    if (p_quality > 0.0) {
        float t = max(2.0, 8.0 * u_scale); vec3 flat_ = src((floor(q * u_res / t) + 0.5) * t / u_res);
        vec3 mixed = vec3(luma(c)) + (flat_ - luma(flat_));
        c = mix(c, floor(mixed * 24.0 + 0.5) / 24.0, p_quality);
    }
    return c;
}
