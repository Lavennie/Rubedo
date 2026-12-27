vec3 effect(vec2 uv) {
    vec3 c = tex(uv); float a = radians(p_angle);
    float x = dot(rel(uv, vec2(0.5)), vec2(cos(a), sin(a))) / p_scale + t_speed;
    vec3 k = hsv2rgb(vec3(fract(x), 0.8, 1.0));
    vec3 o = p_mode == 0 ? screen(c, k * 0.7) : p_mode == 1 ? overlay(c, k) : k + (luma(c) - luma(k));
    return mix(c, o, p_amount);
}
