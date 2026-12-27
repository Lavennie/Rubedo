vec3 to_ycc(vec3 c) { float y = dot(c, vec3(0.299, 0.587, 0.114)); return vec3(y, (c.r - y) * 0.713, (c.b - y) * 0.564); }
vec3 effect(vec2 uv) {
    float row = uv.y * u_res.y / max(u_scale, 0.001);
    vec2 q = uv; q.x += p_wobble * u_scale * sin(row / 9.0 + u_time * 9.0) / u_res.x;
    float band = exp(-pow((uv.y - fract(u_time * 0.13)) * 22.0, 2.0)) * p_tracking;
    q.x += band * (noise(vec2(row * 0.4, u_time * 30.0)) - 0.5) * 0.08;
    float d = p_bleed * u_scale;
    vec2 chroma = vec2(0.0);
    for (int i = 0; i < 9; i++) chroma += to_ycc(src(q - vec2((float(i) / 4.0 - 1.0) * d + d * 0.5, 0.0) / u_res)).yz;
    chroma /= 9.0;
    float y = to_ycc(src(q)).x, r = y + chroma.x * 1.403, b = y + chroma.y * 1.773;
    vec3 c = vec3(r, (y - 0.299 * r - 0.114 * b) / 0.587, b);
    float h = hash21(vec2(floor(row / 2.0), floor(u_time * 24.0)));
    c += (step(0.985, h) * 0.47 + (h - 0.5) * 0.16) * p_noise;
    return c + band * hash21(uv * u_res + u_time) * 0.35;
}
