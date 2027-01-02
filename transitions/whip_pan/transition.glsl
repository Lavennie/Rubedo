// a very fast swing of the camera from one picture to the other
vec4 transition(vec2 uv, float t) {
    float e = t < 0.5 ? 0.5 * pow(2.0 * t, 4.0) : 1.0 - 0.5 * pow(2.0 - 2.0 * t, 4.0);
    vec2 d = p_direction == 0 ? vec2(1, 0) : p_direction == 1 ? vec2(-1, 0) : p_direction == 2 ? vec2(0, 1) : vec2(0, -1);
    float speed = t < 0.5 ? pow(2.0 * t, 3.0) : pow(2.0 - 2.0 * t, 3.0);
    float len = speed * p_blur * 0.28;
    vec4 sum = vec4(0.0);
    for (int i = 0; i < 24; i++) {
        float o = (float(i) / 23.0 - 0.5) * len;
        vec2 p = uv + d * (e + o);
        float along = dot(p - 0.5, d) + 0.5;
        sum += along <= 1.0 && along >= 0.0 ? from(p) : along > 1.0 ? to(p - d) : from(p);
    }
    return sum / 24.0;
}
