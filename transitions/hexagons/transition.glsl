// a honeycomb of the new picture grows cell by cell
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y, s = asp / p_count;
    vec2 p = uv * vec2(asp, 1.0) / s, r = vec2(1.0, 1.7320508);
    vec2 a = mod(p, r) - r * 0.5, b = mod(p - r * 0.5, r) - r * 0.5;
    vec2 f = dot(a, a) < dot(b, b) ? a : b, id = p - f;
    vec2 centre = id * s / vec2(asp, 1.0);
    float start = p_order == 0 ? length((centre - 0.5) * vec2(asp, 1.0)) / length(vec2(asp, 1.0)) * 2.0 :
                  p_order == 1 ? sat(centre.x) : hash21(floor(id * 7.0 + 0.5));
    float k = sat((t - sat(start) * 0.65) / 0.35);
    vec2 h = abs(f);
    float d = max(h.x, dot(h, vec2(0.5, 0.8660254))) * 2.0;        // 1 on the side of a cell
    float px = 2.0 * p_count / u_res.x;
    float m = k >= 1.0 ? 1.0 : k <= 0.0 ? 0.0 : smoothstep(px, -px, d - k * 1.04);
    float line = (1.0 - smoothstep(0.0, 0.08, abs(d - k * 1.04))) * step(0.001, k) * (1.0 - smoothstep(0.75, 1.0, k));
    vec4 col = mix(from(uv), to(uv), m);
    col.rgb += 0.5 * line * col.a;
    return col;
}
