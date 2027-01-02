// ink soaks out from a few spots and leaves the new picture behind it
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y;
    vec2 p = uv * vec2(asp, 1.0);
    vec2 warp = vec2(fbm(p * 4.0), fbm(p * 4.0 + 7.3)) - 0.5;
    float reach = -10.0, far = length(vec2(asp, 1.0));
    for (int i = 0; i < p_blots; i++) {
        vec2 h = hash22(vec2(float(i), 3.1));
        float start = hash11(float(i) * 7.7) * 0.25;
        float k = sat((t - start) / (0.92 - start));
        float radius = k * k * far * 1.05 + k * 0.08;
        vec2 d = p + warp * 0.55 * p_rough - h * vec2(asp, 1.0);
        reach = max(reach, radius - length(d) - (1.0 - sat(k * 20.0)));
    }
    reach += (fbm(p * 22.0) - 0.5) * 0.09 * p_rough;
    float done = smoothstep(0.9, 1.0, t);
    float wet = mix(smoothstep(0.0, 0.012, reach), 1.0, done);
    float shown = mix(smoothstep(0.07, 0.16, reach), 1.0, done);
    vec4 old = from(uv);
    vec4 inked = layer_over(vec4(p_ink, 1.0), old);
    return mix(mix(old, inked, wet), to(uv), shown);
}
