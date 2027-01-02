// the picture folds into a turning kaleidoscope and unfolds as the new one
vec2 mirrored(vec2 p) { return 1.0 - abs(1.0 - mod(p, 2.0)); }
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y, k = sin(3.14159265 * t);
    vec2 p = (uv - 0.5) * vec2(asp, 1.0);
    float r = length(p), a = atan(p.y, p.x);
    float slice = 6.2831853 / float(p_sides);
    float b = abs(mod(a + t * p_spin * 3.14159265, slice) - slice * 0.5);
    vec2 q = vec2(cos(b), sin(b)) * r * (1.0 - 0.3 * k);
    vec2 folded = mirrored(q / vec2(asp, 1.0) + 0.5 + vec2(k * 0.15, 0.0));
    vec2 s = mix(uv, folded, smoothstep(0.0, 0.5, k));
    return mix(from(s), to(s), smoothstep(0.35, 0.65, t));
}
