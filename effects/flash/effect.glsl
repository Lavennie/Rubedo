vec3 effect(vec2 uv) { return mix(tex(uv), p_color, p_intensity * exp(-p_decay * fract(t_rate))); }
