// drops land one after another, run into each other and show the new picture through the water
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y, cell = asp / float(p_drops);
    vec2 p = uv * vec2(asp, 1.0);
    vec2 base = floor(p / cell);
    float k_blend = cell * 0.22;
    float d = 10.0;                       // distance to the water's edge, negative inside
    vec2 normal = vec2(0.0);
    for (int j = -3; j <= 3; j++) for (int i = -3; i <= 3; i++) {
        vec2 id = base + vec2(i, j), h = hash22(id + 11.3);
        vec2 c = (id + 0.15 + 0.7 * h) * cell;
        float start = hash21(id + 4.7) * 0.55;
        float k = sat((t - start) / (0.97 - start));
        if (k <= 0.0) continue;
        float radius = cell * (0.28 * sat(k * 9.0) * (0.6 + h.y) + 1.5 * k * k * k);
        vec2 away = p - c;
        float dist = length(away);
        float e = dist - radius;
        float mixing = sat(0.5 + 0.5 * (d - e) / k_blend);
        d = mix(d, e, mixing) - k_blend * mixing * (1.0 - mixing);
        normal = mix(normal, away / max(dist, 1e-5), mixing);
    }
    float px = 1.2 / u_res.y;
    float done = smoothstep(0.9, 1.0, t);
    float cover = mix(smoothstep(px, -px, d), 1.0, done);
    float depth = sat(-d / (cell * 0.32));                   // 0 at the edge of the water, 1 well inside
    float edge = (1.0 - depth) * (1.0 - depth) * (1.0 - smoothstep(0.65, 0.92, t));
    float len = max(length(normal), 1e-4);
    vec2 n = normal / len * min(len, 1.0);
    vec2 bend = -n * edge * cell * 0.6 * p_lens;
    vec4 water = to(uv + bend / vec2(asp, 1.0));
    float light = dot(n, normalize(vec2(-0.6, -0.8)));
    water.rgb *= 1.0 - 0.3 * edge * sat(-light + 0.4) * step(0.0, -d);
    water.rgb += (pow(sat(light), 5.0) * smoothstep(0.0, 0.35, depth) * (1.0 - smoothstep(0.35, 0.8, depth)) * 0.9
                  + pow(sat(-light), 3.0) * edge * 0.35) * water.a * (1.0 - done);
    vec4 old = from(uv);
    old.rgb *= 1.0 - 0.3 * exp(-abs(d - cell * 0.06) / (cell * 0.06)) * sat(light * -1.0 + 0.3) * (1.0 - done) * step(0.0, d);
    return mix(old, water, cover);
}
