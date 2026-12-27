vec3 effect(vec2 uv) {
    vec3 c = tex(uv), ghost = src(uv + vec2(p_thickness * u_scale) / u_res);
    vec3 o = mix(c, max(c, ghost), 0.45);
    float room = fbm(uv * vec2(aspect(), 1.0) * 2.5 + 4.0);
    o = mix(o, p_room * (0.6 + room), p_room_amount);
    o = screen(o, src(vec2(1.0 - uv.x, uv.y * 0.9 + 0.05)) * p_reflect * 0.35);
    o = mix(o, o * p_tint * 1.3, p_tint_amount);
    float x = uv.x * aspect() + uv.y * 0.8 - t_speed * 3.0;
    float stripe = smoothstep(0.0, 0.02, fract(x * 0.6)) * (1.0 - smoothstep(0.14, 0.16, fract(x * 0.6))) + 0.5 * smoothstep(0.22, 0.23, fract(x * 0.6)) * (1.0 - smoothstep(0.27, 0.28, fract(x * 0.6)));
    return screen(o, vec3(stripe * p_glare * 0.22 * (1.0 - uv.y * 0.5)));
}
