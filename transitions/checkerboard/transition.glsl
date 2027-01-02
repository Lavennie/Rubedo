// squares flip over to the new picture in two waves, like a chess board
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y, cell = asp / float(p_squares);
    vec2 g = uv * vec2(asp, 1.0) / cell, id = floor(g), f = fract(g) - 0.5;
    float odd = mod(id.x + id.y, 2.0);
    float start = odd * 0.4 + uv.x * 0.2;
    float k = sat((t - start) / 0.4);
    if (k <= 0.0) return from(uv);
    if (k >= 1.0) return to(uv);
    float w = abs(cos(k * 3.14159265));
    if (abs(f.x) > 0.5 * w) return vec4(0.0);
    vec2 q = (id + 0.5 + vec2(f.x / max(w, 1e-3), f.y)) * cell / vec2(asp, 1.0);
    vec4 col = k < 0.5 ? from(q) : to(q);
    col.rgb *= 0.35 + 0.65 * w;
    return col;
}
