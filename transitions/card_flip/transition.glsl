// the picture turns over like a card, with the new one on its back
vec4 transition(vec2 uv, float t) {
    float e = t * t * (3.0 - 2.0 * t), angle = e * 3.14159265;
    vec2 s = uv - 0.5;
    if (p_direction == 1) s = s.yx;
    s *= 1.0 + 0.25 * sin(angle);
    float back = step(1.5707963, angle);
    float a = angle - back * 3.14159265;
    float eye = 2.5, ca = cos(a), sa = sin(a);
    float u = s.x * eye / max(ca * eye - s.x * sa, 1e-4);
    float y = s.y * (eye + u * sa) / eye;
    if (abs(u) > 0.5 || abs(y) > 0.5) return vec4(0.0);
    vec2 q = vec2(u, y) + 0.5;
    if (p_direction == 1) q = q.yx;
    vec4 col = back > 0.5 ? to(q) : from(q);
    col.rgb *= 0.4 + 0.6 * ca;
    return col;
}
