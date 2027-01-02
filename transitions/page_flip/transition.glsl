// the old picture is a page: it curls up along a line that travels across and shows the new one
vec4 page(vec2 q) {                       // q.x runs from the spine
    return from_in(vec2(p_direction == 0 ? q.x : 1.0 - q.x, q.y));
}
vec4 transition(vec2 uv, float t) {
    float x = p_direction == 0 ? uv.x : 1.0 - uv.x;
    float r = p_curl, e = t * t * (3.0 - 2.0 * t);
    float fold = 1.0 - e * (1.0 + r + p_tilt + 0.02) + p_tilt * (1.0 - uv.y) * (1.0 - e) - p_tilt * (1.0 - uv.y) * e * 0.0;
    float start = 1.0 + p_tilt * (1.0 - uv.y);
    fold = mix(start, -r - 0.02 - p_tilt * uv.y, e);
    float d = x - fold;
    vec4 under = to(uv);
    if (d > 0.0) under.rgb *= 1.0 - 0.45 * exp(-max(d - r, 0.0) * 14.0) * sat(e * 8.0) * (1.0 - smoothstep(0.85, 1.0, e));
    vec4 col = under;
    if (d <= 0.0) {
        col = page(vec2(x, uv.y));
        col.rgb *= 1.0 - 0.25 * exp(d * 30.0) * sat(e * 8.0);
        col = layer_over(col, under);
        float back = fold + 3.14159265 * r - d;            // the part already turned over
        if (back <= 1.0) {
            vec4 b = page(vec2(back, uv.y));
            b.rgb = mix(b.rgb, vec3(0.92) * b.a, 0.72) * (0.93 + 0.07 * sat(-d * 8.0));
            col = layer_over(b, col);
        }
    } else if (d < r) {
        float a = asin(d / r);
        float front = fold + r * a, back = fold + r * (3.14159265 - a);
        if (front <= 1.0) {
            vec4 f = page(vec2(front, uv.y));
            f.rgb *= 1.0 - 0.35 * d / r;
            col = layer_over(f, col);
        }
        if (back <= 1.0) {
            vec4 b = page(vec2(back, uv.y));
            b.rgb = mix(b.rgb, vec3(0.92) * b.a, 0.72) * (0.7 + 0.35 * cos(a) + 0.05);
            col = layer_over(b, col);
        }
    }
    return col;
}
