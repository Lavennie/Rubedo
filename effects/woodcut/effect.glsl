vec3 effect(vec2 uv) {
    vec2 p = uv * u_res / u_scale;
    float l = sat((luma(blur_disc(uv, 2.0 * u_scale)) - 0.5) * p_contrast + 0.5);
    float y = p.y + (fbm(p / 90.0) - 0.5) * p_waviness * 60.0 + l * 14.0;
    float d = abs(fract(y / p_spacing) - 0.5) * 2.0;
    float ink = smoothstep(l - 0.08, l + 0.08, d + (noise(p / 3.0) - 0.5) * 0.2);
    return mix(p_paper, p_ink, ink);
}
