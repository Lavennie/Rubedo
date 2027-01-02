// the old picture folds up like an accordion and slides away
vec4 transition(vec2 uv, float t) {
    float e = t * t * (3.0 - 2.0 * t);
    float width = 1.0 - e;
    vec4 under = to(uv);
    if (width <= 1e-4) return under;
    if (uv.x > width) {
        under.rgb *= 1.0 - 0.45 * exp(-(uv.x - width) * 22.0) * sat(e * 6.0);
        return under;
    }
    float x = uv.x / width, n = float(p_folds) * 2.0;
    float panel = floor(x * n), f = fract(x * n);
    float odd = mod(panel, 2.0) * 2.0 - 1.0;
    float squash = sqrt(max(1.0 - width * width, 0.0));
    float lift = 0.07 * squash * (odd > 0.0 ? 1.0 - f : f);
    float y = (uv.y - 0.5) * (1.0 + lift * 2.0) + 0.5;
    if (y < 0.0 || y > 1.0) return under;
    vec4 col = from(vec2(x, y));
    col.rgb *= 1.0 + squash * (odd > 0.0 ? 0.18 * (1.0 - f) : -0.55 * (0.4 + 0.6 * f));
    return layer_over(col, under);
}
