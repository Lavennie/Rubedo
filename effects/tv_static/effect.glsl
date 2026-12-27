vec3 effect(vec2 uv) {
    float f = floor(u_time * 30.0);
    vec2 q = uv; q.y = fract(q.y + u_time * p_roll);
    float line = floor(uv.y * 90.0);
    q.x += (noise(vec2(uv.y * 14.0, f * 0.7)) - 0.5) * p_tear * 0.1 + step(0.96, hash21(vec2(line, f))) * p_tear * 0.06;
    vec3 c = tex(fract(q)); c = mix(c, vec3(luma(c)), p_mono);
    float n = hash21(floor(uv * u_res / max(1.0, p_size * u_scale)) + f * 13.0);
    return mix(c, vec3(n), p_amount * (0.7 + 0.3 * noise(vec2(uv.y * 5.0 - u_time * 3.0, 0.0))));
}
