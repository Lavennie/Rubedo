vec4 transition(vec2 uv, float t) {
    float power = (1.0 - abs(t * 2.0 - 1.0)) * p_amount, frame = floor(t * 24.0);
    float band = floor(uv.y * (8.0 + 20.0 * hash11(frame)));
    float shift = (hash21(vec2(band, frame)) - 0.5) * 0.3 * power * step(0.6, hash21(vec2(frame, band)));
    bool other = hash21(vec2(band + 9.0, frame)) < 0.25 * power;
    vec2 p = vec2(fract(uv.x + shift), uv.y);
    bool second = (t >= 0.5) != other;
    vec4 c = second ? to(p) : from(p);
    vec2 s = vec2(0.02 * power, 0.0);
    c.r = (second ? to(fract(p + s)) : from(fract(p + s))).r;
    c.b = (second ? to(fract(p - s)) : from(fract(p - s))).b;
    c.rgb = min(c.rgb, vec3(c.a));
    return c;
}
