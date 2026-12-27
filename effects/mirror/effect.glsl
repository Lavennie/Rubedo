vec3 effect(vec2 uv) {
    vec2 a = vec2(p_x1, p_y1), dir = normalize(rel(vec2(p_x2, p_y2), a) + vec2(0.0, 1e-5));
    vec2 n = vec2(dir.y, -dir.x);                 // to the right of the line going down
    if (p_side == 1) n = -n;
    vec2 q = rel(uv, a); float s = dot(q, n);
    if (s <= 0.0) return tex(uv);
    return src(unrel(q - n * (2.0 * s + p_gap), a));
}
