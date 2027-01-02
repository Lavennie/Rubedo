// the blades of a shutter close over the old picture and open on the new one
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y;
    vec2 p = (uv - 0.5) * vec2(asp, 1.0);
    float k = t < 0.5 ? t * 2.0 : (1.0 - t) * 2.0;
    k = k * k * (3.0 - 2.0 * k);
    vec4 scene = t < 0.5 ? from(uv) : to(uv);
    float n = float(p_blades), far = length(vec2(asp, 1.0)) * 0.5;
    float step_a = 6.2831853 / n;
    vec2 q = rot(k * 1.4) * p;
    float a = atan(q.y, q.x), seg = floor(a / step_a + 0.5);
    float d = length(q) * cos(a - seg * step_a);                // distance to a polygon side
    float open = far * (1.0 - k) / cos(step_a * 0.5) * 1.02;
    float px = 1.0 / u_res.y;
    float blade = smoothstep(-px, px, d - open) * step(1e-5, k);
    float local = fract((a + step_a * 0.5) / step_a);
    vec3 col = p_metal * (0.75 + 0.5 * local) + 0.12 * smoothstep(0.94, 1.0, local);
    col += 0.25 * exp(-abs(d - open) * 220.0);
    if (k > 0.999) blade = 1.0;
    return layer_over(vec4(col, 1.0) * blade, scene);
}
