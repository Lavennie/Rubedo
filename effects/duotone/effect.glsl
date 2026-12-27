vec3 effect(vec2 uv) {
    vec3 d[6] = vec3[](vec3(40,20,5), vec3(45,20,80), vec3(5,45,20), vec3(60,10,70), vec3(5,20,60), vec3(0));
    vec3 l[6] = vec3[](vec3(255,236,200), vec3(232,214,255), vec3(190,255,90), vec3(255,190,90), vec3(150,240,255), vec3(255));
    vec3 dark = p_style == 6 ? p_dark : d[min(p_style, 5)] / 255.0, light = p_style == 6 ? p_light : l[min(p_style, 5)] / 255.0;
    return mix(dark, light, dot(tex(uv), vec3(0.299, 0.587, 0.114)));
}
