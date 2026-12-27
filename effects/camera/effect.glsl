vec3 effect(vec2 uv) {
    vec2 p = (uv - 0.5) * u_res + vec2(p_pan_x, p_pan_y) * u_res / 2.0;
    return src(rot(radians(p_rotate)) * p / p_zoom / u_res + 0.5);
}
