vec3 effect(vec2 uv) {
    float s = max(1.0, float(p_size) * u_scale); vec2 cell = floor(uv * u_res / s);
    float l = sat((luma(src((cell + 0.5) * s / u_res)) - 0.5) * p_contrast + 0.5), t;
    if (p_pattern == 0) { int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5); ivec2 i = ivec2(mod(cell, 4.0)); t = (float(m[i.y * 4 + i.x]) + 0.5) / 16.0; }
    else if (p_pattern == 1) t = hash21(cell);
    else t = (mod(cell.y, 4.0) + 0.5) / 4.0;
    return l > t ? p_light : p_dark;
}
