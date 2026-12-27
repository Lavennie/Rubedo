vec3 effect(vec2 uv) { return blur_line(uv, u_pass == 0 ? vec2(1, 0) : vec2(0, 1), p_radius * u_scale); }
