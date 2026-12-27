vec3 effect(vec2 uv) {
    vec3 c = tex(uv), k = p_color, o = k;
    if (p_mode == 1) o = c * k; else if (p_mode == 2) o = screen(c, k); else if (p_mode == 3) o = overlay(c, k);
    else if (p_mode == 4) o = (1.0 - 2.0 * k) * c * c + 2.0 * k * c;
    else if (p_mode == 5) o = k + (luma(c) - luma(k));
    return mix(c, o, p_amount);
}
