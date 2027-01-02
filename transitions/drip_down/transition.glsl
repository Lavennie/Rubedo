// the old picture runs down the screen in drips
vec4 transition(vec2 uv, float t) {
    float x = uv.x * float(p_drips), i = floor(x), f = x - i;
    float a = hash11(i + 1.7), b = hash11(i + 2.7);
    float speed = mix(a, b, f * f * (3.0 - 2.0 * f));
    speed += (noise(vec2(uv.x * 7.0, 2.0)) - 0.5) * 0.6;
    float delay = sat(speed) * 0.45 * p_unevenness;
    float k = sat((t - delay) / (1.0 - delay));
    float fall = k * k * 1.1;
    vec2 q = vec2(uv.x, uv.y - fall);
    vec4 old = q.y >= 0.0 ? from(q) : vec4(0.0);
    return layer_over(old, to(uv));
}
