// a curtain falls shut over the old picture and opens on the new one
vec4 transition(vec2 uv, float t) {
    float closed = t < 0.5 ? smoothstep(0.0, 0.45, t) : 1.0 - smoothstep(0.55, 1.0, t);
    vec4 scene = t < 0.5 ? from(uv) : to(uv);
    float x = uv.x < 0.5 ? uv.x : 1.0 - uv.x;
    float sway = 0.035 * uv.y * sin(3.14159265 * closed) + 0.01 * sin(uv.y * 9.0 + t * 30.0) * sin(3.14159265 * closed);
    float edge = closed * 0.5 * 1.08 - sway * step(closed, 0.999);
    if (closed <= 0.0 || x >= edge) {
        float shade = closed > 0.0 ? 1.0 - 0.5 * exp(-(x - edge) * 40.0) : 1.0;
        scene.rgb *= shade;
        return scene;
    }
    float u = x / max(edge, 1e-4);
    float wave = sin(u * float(p_folds) * 3.14159265 + sin(uv.y * 4.0) * 0.4);
    vec3 col = p_cloth * (0.55 + 0.45 * wave * wave) + vec3(0.18) * pow(max(wave, 0.0), 8.0);
    col *= (0.75 + 0.25 * uv.y) * (0.6 + 0.4 * smoothstep(0.0, 0.08, edge - x));
    col *= 0.93 + 0.07 * noise(vec2(u * 200.0, uv.y * 300.0));
    float hem = smoothstep(0.93, 0.945, uv.y) * (1.0 - smoothstep(0.965, 0.98, uv.y));
    col = mix(col, vec3(0.85, 0.65, 0.25), hem * 0.9);
    return vec4(col, 1.0);
}
