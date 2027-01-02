// the new picture pushes the old one flat
vec4 transition(vec2 uv, float t) {
    float e = t * t * (3.0 - 2.0 * t);
    vec2 s = p_direction == 0 ? uv : uv.yx;
    bool second = s.x > 1.0 - e;
    vec2 q = second ? vec2((s.x - (1.0 - e)) / max(e, 1e-4), s.y) : vec2(s.x / max(1.0 - e, 1e-4), s.y);
    vec2 w = p_direction == 0 ? q : q.yx;
    vec4 col = second ? to(w) : from(w);
    float crease = exp(-abs(s.x - (1.0 - e)) * 35.0) * sin(3.14159265 * e);
    col.rgb *= 1.0 - 0.5 * crease;
    return col;
}
