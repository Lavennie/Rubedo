vec4 transition(vec2 uv, float t) {
    if (t >= 0.999) return to(uv);
    if (t <= 0.001) return from(uv);
    float x = uv.x * float(p_drips), cell = floor(x), u = fract(x) * 2.0 - 1.0;
    float len = hash11(cell + 3.0) * 0.45;
    float edge = t * 1.55 - 0.05 + 0.04 * sin(x * 2.3) + 0.03 * sin(x * 5.1 + 1.0) - 0.45 + len * sqrt(sat(1.0 - u * u)) - 0.02;
    float depth = edge - uv.y;
    vec4 c = depth > 0.0 ? to(uv) : from(uv);
    float rim = sat(1.0 - abs(depth - 0.012) / 0.03) * p_rim * step(-0.002, depth);
    vec3 slime = p_tint * (0.9 + 0.5 * pow(sat(1.0 - abs(depth - 0.02) / 0.008), 2.0));
    return mix(c, vec4(sat(slime), 1.0), rim);
}
