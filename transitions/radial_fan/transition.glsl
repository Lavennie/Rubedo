// curved blades sweep round the middle and uncover the new picture
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y;
    vec2 p = (uv - 0.5) * vec2(asp, 1.0);
    float r = length(p);
    float a = atan(p.y, p.x) / 6.2831853 + p_swirl * r * 0.4;
    float x = fract(a * float(p_fans));
    float soft = 0.02;
    float m = sat((t * (1.0 + soft) - x) / soft);
    if (t <= 0.001) m = 0.0;
    if (t >= 0.999) m = 1.0;
    vec4 col = mix(from(uv), to(uv), m);
    float edge = (1.0 - smoothstep(0.0, 0.05, abs(x - t * (1.0 + soft)))) * sin(3.14159265 * t);
    col.rgb += 0.35 * edge * col.a;
    return col;
}
