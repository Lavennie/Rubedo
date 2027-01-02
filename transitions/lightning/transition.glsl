// lightning strikes, and in its flash the picture changes
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y;
    vec2 p = uv * vec2(asp, 1.0);
    float beat = floor(t * 14.0);
    float flash = exp(-pow((t - 0.5) * 9.0, 2.0));
    float alive = smoothstep(0.08, 0.3, t) * (1.0 - smoothstep(0.65, 0.9, t));
    float light = 0.0, core = 0.0;
    for (int i = 0; i < p_bolts; i++) {
        float fi = float(i);
        float x = asp * (fi + 0.5) / float(p_bolts)
                + (fbm(vec2(uv.y * 5.0, fi * 9.0 + beat)) - 0.5) * 0.7
                + (noise(vec2(uv.y * 40.0, beat + fi)) - 0.5) * 0.05;
        float d = abs(p.x - x);
        float on = step(0.3, hash21(vec2(fi, beat))) * alive;
        core += smoothstep(0.006, 0.001, d) * on;
        light += exp(-d * 18.0) * on;
    }
    vec4 col = t < 0.5 ? from(uv) : to(uv);
    col.rgb += p_glow * light * 0.7 * col.a + vec3(core);
    col.rgb = mix(col.rgb, vec3(col.a), flash * 0.95);
    return col;
}
