vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y) * u_res, d = uv * u_res - c;
    float k = sat(1.0 - length(d) / (p_radius * max(u_res.x, u_res.y) / 2.0));
    return src((c + rot(-radians(p_angle) * k * k) * d) / u_res);
}
