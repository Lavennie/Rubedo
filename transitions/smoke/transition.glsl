// smoke billows up, covers the old picture and clears on the new one
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y;
    vec2 p = uv * vec2(asp, 1.0) / p_scale * 3.0;
    vec2 w = vec2(fbm(p + vec2(0.0, t * 3.0)), fbm(p + vec2(5.2, t * 2.0)));
    float n = fbm(p + w * 2.2 + vec2(0.0, t * 2.5));
    float amount = sin(3.14159265 * t);
    float cloud = sat((n - 1.0 + amount * 1.65) * 2.4) * sat(amount * 4.0);
    cloud = max(cloud, smoothstep(0.75, 1.0, amount));
    vec4 scene = mix(from(uv + (w - 0.5) * amount * 0.06), to(uv + (w - 0.5) * amount * 0.06),
                     smoothstep(0.4, 0.6, t + (n - 0.5) * 0.2 * amount));
    vec3 col = p_smoke * (0.72 + 0.4 * fbm(p * 2.0 - w + t));
    return layer_over(vec4(col, 1.0) * cloud, scene);
}
