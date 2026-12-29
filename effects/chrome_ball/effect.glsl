vec3 effect(vec2 uv) {
    vec2 c = vec2(p_center_x, p_center_y), d = rel(uv, c) / p_radius; float r = length(d), px = 1.5 / (p_radius * u_res.y);
    vec3 back = blur_disc(uv, p_background_blur * u_scale);
    vec2 sh = (d - vec2(0.1, 1.02)) * vec2(1.0, 4.0);
    back *= 1.0 - p_shadow * 0.75 * exp(-dot(sh, sh) * 1.2);
    if (r > 1.0 + px) return back;
    float z = sqrt(max(0.0, 1.0 - r * r));
    vec3 n = vec3(d, z), ref = reflect(vec3(0, 0, -1), n);
    float phi = atan(ref.x, ref.z), v = acos(clamp(-ref.y, -1.0, 1.0)) / PI;
    vec3 col = src(vec2(phi / TAU * p_warp_amount + 0.5 + t_spin, v));
    float seam = 0.5 * smoothstep(PI - 1.1, PI, abs(phi));     // fade into the other side where they meet
    if (seam > 0.0) col = mix(col, src(vec2((phi - TAU * sign(phi)) / TAU * p_warp_amount + 0.5 + t_spin, v)), seam);
    col = mix(col, col * p_tint * 1.3, p_tint_amount);
    col *= 0.55 + 0.45 * z + 0.3 * pow(r, 6.0);
    col += pow(sat(1.0 - length(d - vec2(-0.38, -0.45)) * 2.4), 2.0) * 0.9 + p_tint * pow(r, 12.0) * 0.4;
    return mix(col, back, sat((r - 1.0) / px + 0.5));
}
