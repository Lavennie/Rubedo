vec3 effect(vec2 uv) {
    float h = p_horizon;
    if (uv.y < h) return p_squeeze == 1 ? tex(vec2(uv.x, uv.y / h)) : tex(uv);
    float d = (uv.y - h) / (1.0 - h), my = p_squeeze == 1 ? 1.0 - d : 2.0 * h - uv.y;
    float persp = 1.0 / (d * 3.0 + 0.35), t = t_speed * TAU;
    float k = u_res.y / (max(5.0, p_waves) * u_scale);
    float w = sin(d * persp * 14.0 * k * 0.4 - t + noise(vec2(uv.x * 9.0, d * 9.0)) * 3.0) + 0.6 * sin(uv.x * 40.0 * k * 0.2 + t * 0.7 + d * 30.0);
    vec2 o = vec2(w * 0.6, w) * p_ripple * u_scale * sat(d * 4.0) / u_res;
    vec3 c = src(vec2(uv.x, my) + o);
    c = mix(c, c * p_tint * 1.8, p_tint_amount);
    c = mix(c, p_tint * 0.35, p_fade * d);
    return c + pow(sat(w * 0.6), 4.0) * 0.18 * (1.0 - d);
}
