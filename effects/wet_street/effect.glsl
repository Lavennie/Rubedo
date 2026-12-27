vec3 effect(vec2 uv) {
    float h = p_horizon; vec3 c = tex(uv);
    if (uv.y < h) return c * (1.0 - p_darkness * 0.3);
    float d = (uv.y - h) / (1.0 - h), z = 1.0 / (d + 0.12);
    vec2 g = vec2((uv.x - 0.5) * aspect() * z, z);
    float puddle = smoothstep(0.75 - p_puddles * 0.55, 0.85 - p_puddles * 0.55, fbm(g * vec2(1.3, 2.2)));
    vec2 o = vec2(0.0);
    vec2 cell = floor(g * 3.0), f = fract(g * 3.0) - 0.5; vec2 hh = hash22(cell);
    float k = fract(u_time * (0.6 + hh.x * 0.6) + hh.y);
    float ring = exp(-pow((length(f - (hh - 0.5) * 0.4) - k * 0.45) * 22.0, 2.0)) * (1.0 - k) * p_ripples;
    o += normalize(f + 1e-4) * ring * 0.02 * puddle;
    vec2 m = vec2(uv.x + (noise(g * 14.0) - 0.5) * 0.02 * (1.0 - puddle), 2.0 * h - uv.y) + o;
    vec3 sum = vec3(0.0);
    for (int i = 0; i < 16; i++) sum += src(m - vec2(0.0, (float(i) / 15.0 - 0.3) * p_stretch * u_scale * (1.0 - puddle * 0.9) / u_res.y));
    sum /= 16.0;
    vec3 ground = p_color * (0.6 + 0.8 * noise(g * 45.0)) + c * 0.12;
    vec3 wet = mix(ground + sum * sum * 0.6, sum * 0.85, puddle);
    return mix(c, wet + ring * puddle * 0.3, smoothstep(0.0, 0.03, d));
}
