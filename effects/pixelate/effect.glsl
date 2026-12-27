vec3 pick(vec2 centre, float s) {
    if (p_smooth == 0) return src(centre / u_res);
    vec3 sum = vec3(0.0);
    for (int j = 0; j < 4; j++) for (int i = 0; i < 4; i++) sum += src((centre + (vec2(i, j) / 4.0 - 0.375) * s) / u_res);
    return sum / 16.0;
}
vec3 effect(vec2 uv) {
    float s = float(p_size) * u_scale; if (s <= 1.0) return tex(uv);
    vec2 p = uv * u_res;
    if (p_shape == 1) {
        vec2 h = vec2(s, s * 1.73205), a = mod(p, h) - h * 0.5, b = mod(p - h * 0.5, h) - h * 0.5;
        vec2 g = dot(a, a) < dot(b, b) ? a : b; return pick(p - g, s);
    }
    vec2 cell = floor(p / s), centre = (cell + 0.5) * s;
    if (p_shape == 3) { vec2 f = fract(p / s); centre += (f.x > f.y ? vec2(0.17, -0.17) : vec2(-0.17, 0.17)) * s; }
    vec3 c = pick(centre, s);
    if (p_shape == 2) c *= sat(s * 0.5 - length(p - centre) + 0.5);
    return c;
}
