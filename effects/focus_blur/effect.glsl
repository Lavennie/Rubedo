vec3 effect(vec2 uv) {
    float k = smoothstep(p_radius, p_radius + p_falloff, length(rel(uv, vec2(p_center_x, p_center_y))));
    return blur_disc(uv, p_blur * u_scale * k) * (1.0 - p_darken * k);
}
