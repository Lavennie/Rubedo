// a rip runs down the old picture, then the two halves are pulled away
float rip(float v) {
    return 0.5 + (noise(vec2(v * 5.0, 1.0)) - 0.5) * 0.13 * p_ragged * 2.0
               + (noise(vec2(v * 31.0, 3.0)) - 0.5) * 0.035 * p_ragged * 2.0;
}
vec4 half_of(vec2 uv, float side, float t) {
    float e = sat((t - 0.22) / 0.78); e = e * e;
    float tear = sat(t / 0.4) * 1.15;
    vec2 asp = p_direction == 0 ? vec2(u_res.x / u_res.y, 1.0) : vec2(1.0);
    // undo the movement of this half: it slides out and tips about its far end
    vec2 pivot = vec2(0.5 + side * 0.35, 1.1);
    vec2 s = p_direction == 0 ? uv : uv.yx;
    float ang = side * (0.22 * e + 0.035 * sat(t / 0.4));
    vec2 q = rot(ang) * ((s - vec2(side * e * 0.95, 0.0) - pivot) * asp) / asp + pivot;
    float jag = (noise(q * vec2(90.0, 120.0)) - 0.5) * 0.012;
    float line = rip(q.y);
    float d = (q.x - line) * side;                    // positive: belongs to this half
    float opened = step(q.y, tear);
    float fibre = (0.008 + 0.014 * noise(vec2(q.y * 70.0, side * 9.0))) * opened * sat(t * 12.0);
    float px = 1.5 / u_res.x;
    float keep = smoothstep(-px, px, d + jag * opened + fibre * step(0.0, side));
    if (keep <= 0.0) return vec4(0.0);
    vec2 back = p_direction == 0 ? q : q.yx;
    vec4 c = from_in(back);
    float lip = (1.0 - smoothstep(fibre * 0.6, fibre + px, abs(d))) * opened * step(0.0005, fibre);
    c = layer_over(vec4(p_paper * (0.87 + 0.13 * noise(q * 180.0)), 1.0) * lip * in_picture(back), c);
    return c * keep;
}
vec4 transition(vec2 uv, float t) {
    if (t <= 0.0) return from(uv);
    vec4 left = half_of(uv, -1.0, t), right = half_of(uv, 1.0, t);
    vec4 sheet = layer_over(right, left);
    vec4 under = to(uv);
    float near = half_of(uv - vec2(0.018, 0.022), -1.0, t).a + half_of(uv - vec2(0.018, 0.022), 1.0, t).a;
    under.rgb *= 1.0 - 0.35 * sat(near) * (1.0 - smoothstep(0.7, 1.0, t));
    return layer_over(sheet, under);
}
