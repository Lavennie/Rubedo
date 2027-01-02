// strips slide in from both sides, one after another
vec4 transition(vec2 uv, float t) {
    vec2 s = p_direction == 0 ? uv : uv.yx;
    float i = floor(s.y * float(p_strips));
    float sign_ = mod(i, 2.0) < 0.5 ? 1.0 : -1.0;
    float start = hash11(i + 3.0) * 0.35;
    float k = sat((t - start) / (1.0 - start));
    k = 1.0 - pow(1.0 - k, 3.0);
    vec2 q = s + vec2(sign_ * (1.0 - k), 0.0);
    vec2 w = p_direction == 0 ? q : q.yx;
    if (q.x >= 0.0 && q.x <= 1.0 && k > 0.0) return to(w);
    vec4 old = from(uv);
    float near = sign_ > 0.0 ? -q.x : q.x - 1.0;
    old.rgb *= 1.0 - 0.45 * exp(-max(near, 0.0) * 30.0) * step(0.001, k);
    return old;
}
