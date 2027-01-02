// the wind pulls the old picture away in thin streaks
vec4 transition(vec2 uv, float t) {
    float x = p_direction == 0 ? uv.x : 1.0 - uv.x;
    float row = floor(uv.y * u_res.y / 3.0);
    float n = noise(vec2(uv.y * 30.0, 4.0)) * 0.6 + hash11(row) * 0.4;
    float front = t * (1.0 + p_streak * 2.0) - p_streak;
    float k = sat((front - x + p_streak * (n - 0.5) * 2.0) / p_streak);
    if (t <= 0.001) k = 0.0;
    if (t >= 0.999) k = 1.0;
    float pull = k * k * p_streak * (1.0 + n * 2.0);
    vec2 q = vec2(x - pull, uv.y);
    vec4 old = q.x >= 0.0 ? from(vec2(p_direction == 0 ? q.x : 1.0 - q.x, q.y)) : vec4(0.0);
    old *= 1.0 - smoothstep(0.35, 1.0, k);
    return layer_over(old, to(uv));
}
