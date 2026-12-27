vec3 effect(vec2 uv) { return blur_disc(uv, p_radius * u_scale * energy(uv, 0.0)); }
