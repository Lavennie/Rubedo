vec3 effect(vec2 uv) {
    vec3 c = tex(uv); c = mix(vec3(luma(c)), c, p_saturation);
    vec3 floor_ = mix(vec3(p_lift), p_tint * p_lift / max(0.05, luma(p_tint)), 0.6);
    return floor_ + c * (1.0 - p_soft - floor_);
}
