vec3 effect(vec2 uv) {
    float step_ = floor(t_rate); vec3 light = vec3(0.0);
    for (int i = 0; i < p_spots; i++) {
        vec2 h = hash22(vec2(float(i), step_));
        vec3 k = hsv2rgb(vec3(hash21(vec2(step_, float(i) + 3.0)), 0.85, 1.0));
        float d = length(rel(uv, h)) / p_size;
        light += k * exp(-d * d * 2.0);
    }
    return screen(tex(uv), light * p_intensity);
}
