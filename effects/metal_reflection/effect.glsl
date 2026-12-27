vec3 effect(vec2 uv) {
    float a = radians(p_angle); vec2 dir = vec2(cos(a), sin(a));
    vec2 p = uv * u_res / u_scale;
    vec2 warp = (vec2(fbm(p / 260.0), fbm(p / 260.0 + 5.0)) - 0.5) * p_bumps * 0.14;
    float l = 0.0;
    for (int i = 0; i < 16; i++) l += luma(src(uv + warp + dir * (float(i) / 15.0 - 0.5) * p_brush * u_scale / u_res));
    l = sat((l / 16.0 - 0.5) * p_contrast + 0.5);
    float scratch = noise(vec2(dot(p, vec2(-dir.y, dir.x)) / 1.3, dot(p, dir) / 140.0)) - 0.5;
    l = sat(l + scratch * 0.22);
    vec3 m[5] = vec3[](vec3(0.72, 0.76, 0.82), vec3(1.0, 0.77, 0.33), vec3(0.95, 0.55, 0.38), vec3(0.96, 0.7, 0.66), vec3(0.66, 0.5, 0.95));
    vec3 k = p_metal == 5 ? p_color : m[min(p_metal, 4)];
    vec3 c = l < 0.55 ? k * l * 1.5 : mix(k * 0.825, vec3(1.0), (l - 0.55) * 2.0);
    float band = exp(-pow((fract(uv.x * 0.7 + uv.y * 0.45 + warp.x * 3.0 - t_speed) - 0.5) * 7.0, 2.0));
    return c + band * p_shine * 0.3 * (k + 0.3);
}
