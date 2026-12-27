vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c);
    float r2 = dot(d, d);
    return src(unrel(d * (1.0 + p_amount * r2) / (1.0 + p_amount * 0.35) / p_zoom, c));
}
