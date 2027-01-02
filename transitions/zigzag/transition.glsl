// a saw-toothed edge crosses the screen
vec4 transition(vec2 uv, float t) {
    float r = p_direction == 0 ? uv.x : p_direction == 1 ? 1.0 - uv.x : p_direction == 2 ? uv.y : 1.0 - uv.y;
    float s = p_direction < 2 ? uv.y : uv.x;
    float tooth = abs(fract(s * float(p_teeth) * 0.5) * 2.0 - 1.0) * p_depth;
    float front = mix(-p_depth - p_width, 1.0 + p_width, t);
    float d = r - front - tooth;
    float m = smoothstep(1.5 / u_res.x, -1.5 / u_res.x, d);
    vec4 col = mix(from(uv), to(uv), m);
    float line = p_width > 0.0 ? 1.0 - smoothstep(p_width * 0.8, p_width, abs(d)) : 0.0;
    line *= sat(t * 12.0) * sat((1.0 - t) * 12.0);
    return layer_over(vec4(p_edge, 1.0) * line, col);
}
