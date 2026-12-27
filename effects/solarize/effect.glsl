vec3 effect(vec2 uv) { vec3 c = tex(uv); return mix(c, mix(c, 1.0 - c, step(p_threshold, c)), p_amount); }
