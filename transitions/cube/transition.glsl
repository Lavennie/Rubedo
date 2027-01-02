// the two pictures are two sides of a cube that turns by a quarter
vec4 face(vec2 s, float angle, bool second) {
    // a side of the cube seen in perspective; s is the screen place from the centre
    float eye = 3.0, ca = cos(angle), sa = sin(angle);
    // side centre and its across direction after turning about the upright axis through the middle
    vec2 c = vec2(sa, ca) * 0.5;                     // (x, z) towards the viewer
    vec2 a = vec2(ca, -sa);
    float denom = a.x * eye + s.x * a.y;
    float u = (s.x * (eye - c.y + 0.5) - c.x * eye) / denom;
    if (abs(u) > 0.5 || denom <= 0.0) return vec4(0.0);
    float z = c.y + a.y * u - 0.5;
    float y = s.y * (eye - z) / eye;
    if (abs(y) > 0.5) return vec4(0.0);
    vec2 q = vec2(u, y) + 0.5;
    if (p_direction >= 2) q = q.yx;
    if (p_direction == 1 || p_direction == 3) q = p_direction == 1 ? vec2(1.0 - q.x, q.y) : vec2(q.x, 1.0 - q.y);
    vec4 col = second ? to(q) : from(q);
    col.rgb *= 0.35 + 0.65 * max(ca, 0.0);
    return col;
}
vec4 transition(vec2 uv, float t) {
    float e = t * t * (3.0 - 2.0 * t);
    vec2 q = uv;
    if (p_direction == 1) q.x = 1.0 - q.x;
    if (p_direction == 2) q = q.yx;
    if (p_direction == 3) q = vec2(1.0 - q.y, q.x);
    vec2 s = (q - 0.5) * (1.0 + 0.18 * sin(3.14159265 * e));
    float turn = e * 1.5707963;
    vec4 a = face(s, -turn, false), b = face(s, 1.5707963 - turn, true);
    return layer_over(a, b);
}
