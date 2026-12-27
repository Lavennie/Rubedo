vec3 effect(vec2 uv) {
    float k = 1.0 - smoothstep(p_radius - p_softness * 0.5, p_radius + p_softness * 0.5, length(rel(uv, vec2(p_center_x, p_center_y))));
    vec3 c = tex(uv);
    return mix(c * (1.0 - p_darkness), mix(c, c * p_color * 1.25, p_warmth), k);
}
