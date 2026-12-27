vec3 effect(vec2 uv) { return mix(p_dark, p_light, smoothstep(p_level - p_softness, p_level + p_softness, luma(tex(uv)))); }
