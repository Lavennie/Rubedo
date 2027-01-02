// a heart, star or other shape grows from the middle with the new picture inside it
float heart(vec2 p) {                     // signed distance; the tip is at the bottom
    p = vec2(abs(p.x), 0.55 - p.y);
    if (p.x + p.y > 1.0) return length(p - vec2(0.25, 0.75)) - 0.35355339;
    vec2 a = p - vec2(0.0, 1.0), b = p - 0.5 * max(p.x + p.y, 0.0);
    return sqrt(min(dot(a, a), dot(b, b))) * sign(p.x - p.y);
}
float shape(vec2 p) {                     // about 1 on the outline
    if (p_shape == 1) {
        float a = atan(p.x, -p.y), n = 3.14159265 / 5.0;
        float k = abs(mod(a + n, 2.0 * n) - n) / n;      // 0 at a tip, 1 between
        vec2 tip = vec2(1.0, 0.0), dip = 0.45 * vec2(cos(n), sin(n));
        vec2 dir = vec2(cos(k * n), sin(k * n)), e = dip - tip;
        float r = (tip.x * e.y - tip.y * e.x) / (dir.x * e.y - dir.y * e.x);
        return length(p) / r;
    }
    if (p_shape == 2) return abs(p.x) * 1.3 + abs(p.y);
    if (p_shape == 3) return max(abs(p.x), abs(p.y));
    return max(abs(p.x) * 0.866 - p.y * 0.5, p.y) * 2.0;
}
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y;
    vec2 p = (uv - 0.5) * vec2(asp, 1.0);
    float size = pow(t, 1.6) * length(vec2(asp, 1.0)) * 2.4;
    p = rot(p_spin * 6.2831853 * (1.0 - t)) * p;
    vec2 q = p / max(size, 1e-4);
    float d = p_shape == 0 ? heart(q) * size : (shape(q) - 1.0) * size;
    float soft = max(p_softness, 1.5 / u_res.y);
    float m = smoothstep(soft, -soft, d);
    float rim = (1.0 - smoothstep(p_rim_width * 0.7, p_rim_width, abs(d))) * sat(t * 10.0) * (1.0 - smoothstep(0.85, 1.0, t));
    if (p_rim_width <= 0.0) rim = 0.0;
    float done = smoothstep(0.93, 1.0, t);
    vec4 col = mix(from(uv), to(uv), mix(m * step(1e-5, t), 1.0, done));
    return layer_over(vec4(p_rim, 1.0) * rim, col);
}
