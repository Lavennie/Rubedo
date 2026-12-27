vec3 effect(vec2 uv) {
    float loop = t_rate > 0.0 ? t_rate : p_progress;
    float k = t_rate > 0.0 ? fract(loop) : p_progress, seed = t_rate > 0.0 ? floor(loop) : 0.0;
    vec2 c0 = vec2(p_center_x, p_center_y);
    float jolt = exp(-k * 7.0) * step(0.001, k);
    vec2 sh = (hash22(vec2(floor(u_time * 30.0), 3.0)) - 0.5) * p_shake * 2.0 * u_scale * jolt / u_res;
    vec3 col = src(uv + sh);
    if (k <= 0.001 || k >= 0.999) return col;
    vec2 d = rel(uv, c0) / p_size; float r = length(d), a = atan(d.y, d.x);
    float grow = 1.0 - pow(1.0 - k, 3.0);
    vec2 dir = d / max(r, 0.001);
    float n = fbm3(vec3(d * 5.0 - dir * grow * 2.0 + seed * 9.0, k * 3.0));
    float n2 = fbm3(vec3(d * 13.0 - dir * grow * 4.0 + seed * 3.0, k * 5.0));
    float ball = sat((grow * 0.75 - r + (n - 0.5) * 0.55 + (n2 - 0.5) * 0.2) * 9.0);
    float heat = sat(1.25 - k * 2.1 - r * 0.5 + (n2 - 0.5) * 1.6);
    vec3 fire = mix(p_dark, p_color, smoothstep(0.05, 0.5, heat));
    fire = mix(fire, p_core, smoothstep(0.55, 0.95, heat));
    float alpha = ball * (1.0 - smoothstep(0.55, 1.0, k)) * mix(p_smoke, 1.0, heat);
    col = mix(col, fire, alpha);
    float ring = exp(-pow((r - grow * 1.25) * 22.0, 2.0)) * (1.0 - k) * (1.0 - k);
    col += p_core * ring * 0.6;
    for (int i = 0; i < p_sparks; i++) {
        vec2 h = hash22(vec2(float(i), seed + 1.0)); float an = h.x * TAU, sp = 0.45 + 1.1 * h.y;
        float dist = sp * grow;
        vec2 pos = vec2(cos(an), sin(an)) * dist + vec2(0.0, k * k * 0.35);
        vec2 q = d - pos, ax = normalize(vec2(cos(an), sin(an)) + vec2(0.0, k * 0.8));
        float along = clamp(dot(q, ax), -0.09 * (1.0 - k), 0.0);
        float dd = length(q - ax * along) * p_size;
        col += mix(p_color, p_core, h.y) * sat((2.2 * u_scale * (1.0 - k) - dd * u_res.y) + 0.5) * (1.0 - k);
    }
    col += p_core * exp(-r * 3.0) * exp(-k * 16.0) * 1.6 + p_color * exp(-r * 1.2) * jolt * 0.35;
    return col;
}
