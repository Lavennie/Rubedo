vec3 effect(vec2 uv) {
    float s = max(4.0, p_size * u_scale); vec2 p = uv * u_res / s;
    vec2 n = floor(p); float best = 9.0; vec2 at = vec2(0.0), bo = vec2(0.0);
    for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
        vec2 g = n + vec2(i, j), o = g + hash22(g); float d = length(o - p);
        if (d < best) { best = d; at = o; bo = o - p; }
    }
    float edge_ = 9.0;
    for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) {
        vec2 g = n + vec2(i, j), o = g + hash22(g);
        if (length(o - at) > 0.001) edge_ = min(edge_, dot(0.5 * (bo + o - p), normalize(o - p - bo)));
    }
    vec3 c = src(at * s / u_res); vec3 h = rgb2hsv(c); h.y = sat(h.y * 1.5 + 0.08); c = hsv2rgb(h);
    c *= p_light * (0.75 + 0.3 * noise(p * 4.0) + 0.15 * sin(TAU * t_shimmer + hash21(at) * TAU));
    float lead = sat(p_lead * u_scale * 0.5 - edge_ * s + 0.5);
    return mix(c, p_lead_color, lead);
}
