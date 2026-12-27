vec3 effect(vec2 uv) {
    float h = p_horizon, s = p_size;
    vec2 q = vec2((uv.x - 0.5) / s + 0.5, (uv.y - h) / (h * s) + 1.0);
    bool inside = q.x >= 0.0 && q.x <= 1.0;
    if (uv.y < h) return inside && q.y >= 0.0 ? tex(q) : p_color * (0.3 + 0.4 * uv.y);
    float d = (uv.y - h) / (1.0 - h);
    vec3 floor_ = p_color * (1.0 - d * 0.5);
    vec2 m = vec2(q.x, 2.0 - q.y);
    if (!inside || m.y < 0.0) return floor_;
    vec3 r = blur_disc(m, p_blur * u_scale * d * 3.0);
    return mix(floor_, r, p_gloss * sat(1.0 - d * 1.1));
}
