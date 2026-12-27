vec3 effect(vec2 uv) {
    vec3 c = tex(uv); float l = luma(c);
    if (t_cycle != 0.0) l = 1.0 - abs(mod(l + t_cycle, 2.0) - 1.0);
    vec3 g = l < p_balance ? mix(p_low, p_mid, l / p_balance) : mix(p_mid, p_high, (l - p_balance) / (1.0 - p_balance));
    return mix(c, g, p_amount);
}
