// claws slash through the old picture; the tears open until nothing of it is left
float gap_at(vec2 p, float t, float asp, out float cut) {
    float best = 10.0; cut = 0.0;
    float jag = (noise(p * 38.0) - 0.5) + (noise(p * 95.0) - 0.5) * 0.5;
    for (int s = 0; s < p_swipes; s++) {
        float fs = float(s);
        float start = fs / float(p_swipes) * 0.42;
        float k = sat((t - start) / 0.16);
        if (k <= 0.0) continue;
        vec2 h = hash22(vec2(fs, 5.0));
        vec2 centre = vec2(asp * (0.25 + 0.5 * fract(fs * 0.618 + 0.15)), 0.3 + 0.4 * h.y);
        float a = 1.05 + (h.x - 0.5) * 0.7; if (s % 2 == 1) a = 3.14159265 - a;
        vec2 dir = vec2(cos(a), sin(a)), nor = vec2(-dir.y, dir.x);
        vec2 q = p - centre;
        float u = dot(q, dir), v = dot(q, nor);
        v += 0.06 * sin(u * 3.0 + fs * 2.0);
        float span = 1.5;
        for (int c = 0; c < p_claws; c++) {
            float off = (float(c) - float(p_claws - 1) * 0.5) * 0.13;
            float len = span * (0.75 + 0.25 * hash11(fs * 9.0 + float(c)));
            float head = -len * 0.5 + len * k;
            float along = sat((u + len * 0.5) / len);
            if (u > head || u < -len * 0.5) continue;
            float wide = 0.034 * sin(3.14159265 * clamp(along, 0.03, 0.97));
            float grow = sat((t - start - 0.16) / (0.96 - start - 0.16));
            float opening = grow * grow * 0.9;      // grows smoothly, so no crumbs stay behind
            float d = abs(v - off) - wide * (1.0 + jag * 2.2 * p_ragged) - opening * (1.0 + jag * 0.25 * p_ragged) - jag * 0.012 * p_ragged;
            if (d < best) { best = d; cut = grow; }
        }
    }
    return best;
}
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y, px = 1.0 / u_res.y;
    vec2 p = uv * vec2(asp, 1.0);
    float cut, other;
    float d = gap_at(p, t, asp, cut);
    float done = smoothstep(0.9, 1.0, t);
    float open = mix(smoothstep(px, -px, d), 1.0, done);
    vec4 under = to(uv);
    float shade = gap_at(p - vec2(0.012, 0.016), t, asp, other);
    under.rgb *= 1.0 - 0.45 * smoothstep(-0.004, 0.012, shade) * (1.0 - done);
    vec4 over = from(uv);
    float fibre = 0.009 + 0.012 * noise(p * 60.0) * p_ragged;
    float lip = (1.0 - smoothstep(fibre - px, fibre + px, d)) * step(d, 9.0) * (1.0 - done);
    over = layer_over(vec4(p_paper * (0.88 + 0.12 * noise(p * 150.0)), 1.0) * lip, over);
    return mix(over, under, open);
}
