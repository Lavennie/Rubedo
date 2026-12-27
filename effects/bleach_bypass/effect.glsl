vec3 effect(vec2 uv) { vec3 c = tex(uv); return mix(c, overlay(c, vec3(luma(c))), p_amount); }
