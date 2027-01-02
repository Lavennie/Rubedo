// the old picture rolls up like a scroll
vec4 transition(vec2 uv, float t) {
    float y = p_direction == 0 ? uv.y : 1.0 - uv.y;
    float r = p_size, e = t * t * (3.0 - 2.0 * t);
    float fold = mix(1.0, -r * 2.0 - 0.02, e);
    float d = y - fold;
    vec4 under = to(uv);
    if (d <= 0.0) return from(uv);
    if (d > 2.0 * r) {
        under.rgb *= 1.0 - 0.5 * exp(-(d - 2.0 * r) * 25.0) * sat(e * 8.0) * (1.0 - smoothstep(0.85, 1.0, e));
        return under;
    }
    float q = d / r - 1.0, a = asin(clamp(q, -1.0, 1.0));      // round the roll
    float src = fold + r * (a + 1.5707963) + r * 3.14159265 * 0.0;
    float back = fold + r * (4.712389 - a);
    float use_ = back <= 1.0 ? back : src;
    if (use_ > 1.0) return under;
    vec4 col = from(vec2(uv.x, p_direction == 0 ? use_ : 1.0 - use_));
    if (back <= 1.0) col.rgb = mix(col.rgb, vec3(0.9) * col.a, 0.55);
    col.rgb *= 0.45 + 0.6 * sqrt(max(1.0 - q * q, 0.0));
    return layer_over(col, under);
}
