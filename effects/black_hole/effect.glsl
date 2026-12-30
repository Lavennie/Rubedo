// Every black/white/worm hole that acts together is drawn here in one go.
vec2 pos[8];                                       // centres, in picture heights
float siz[8];

vec3 blend_light(vec3 c, vec3 light, vec3 under) {
    float cover = sat(max(light.r, max(light.g, light.b)));
    if (p_blend == 1) return c + light;
    if (p_blend == 2) return c * (1.0 - cover) + light;
    if (p_blend == 3) return c + light * (1.0 - smoothstep(0.15, 0.6, luma(under)));
    if (p_blend == 4) return c * sat(vec3(1.0 - cover) + light);
    if (p_blend == 5) return mix(c, overlay(c, sat(light / max(cover, 0.05))), cover);
    if (p_blend == 6) return abs(c - sat(light));
    if (p_blend == 7) return c + light * smoothstep(0.3, 0.75, luma(under));
    return screen(c, light);
}

// Where the light reaching this pixel came from
vec2 source_of(vec2 P) {
    vec2 bend = vec2(0.0);
    for (int i = 0; i < all_count; i++) {
        vec2 d = P - pos[i]; float R = siz[i], r2 = dot(d, d), pull = all_pull[i] * all_strength[i];
        if (all_type[i] > 0.5 && all_type[i] < 1.5) bend -= d * pull * R * R * 1.8 / (r2 + R * R * 0.6);
        else bend += d * pull * R * R * 1.9 / (r2 + R * R * 0.12);      // the lens equation of a point mass
    }
    vec2 S = P - bend, turned = vec2(0.0);
    for (int i = 0; i < all_count; i++) {                               // space itself is dragged round
        vec2 d = S - pos[i]; float R = siz[i], near = R * R / (dot(P - pos[i], P - pos[i]) + R * R * 0.35);
        float a = all_drag[i] * all_strength[i] * near * 1.3;
        if (all_type[i] > 0.5 && all_type[i] < 1.5) a = -a * 0.4;
        turned += rot(a) * d - d;                                       // added up, so the order does not matter
    }
    return S + turned;
}

float disk_gas(float a, float rr, float turn) {
    return anoise(a - turn * 3.0 + rr * 1.3, 3.0, rr * 5.0) * 0.7 + anoise(a - turn * 2.5, 8.0, rr * 14.0) * 0.3;
}
float disk_ring(float rr) { return smoothstep(1.35, 1.75, rr) * exp(-max(0.0, rr - 1.8) * 1.5); }

vec3 effect(vec2 uv) {
    float A = aspect(); vec2 P = vec2(uv.x * A, uv.y);
    vec2 middle = vec2(0.0); float weight = 0.0;
    for (int i = 0; i < all_count; i++) {
        siz[i] = max(all_radius[i], 0.005); pos[i] = vec2(all_center_x[i] * A, all_center_y[i]);
        middle += pos[i] * siz[i] * siz[i]; weight += siz[i] * siz[i];
    }
    middle /= weight;
    if (all_count > 1) for (int i = 0; i < all_count; i++) pos[i] = middle + rot(t_orbit * TAU * 0.5) * (pos[i] - middle);

    // the picture behind, bent; close to a hole it is torn round and round it in streaks
    vec2 S = source_of(P);
    vec3 col = src(S / vec2(A, 1.0));
    for (int i = 0; i < all_count; i++) {
        float x = length(P - pos[i]) / siz[i];
        float k = sat(all_drag[i] * 1.2) * sat(all_spin[i] * 4.0) * all_strength[i] * smoothstep(3.0, 1.15, x);
        if (k <= 0.0 || all_type[i] > 0.5) continue;
        vec2 d = S - pos[i];
        float a = -all_t_spin[i] * 5.0;
        vec3 sum = vec3(0.0); float total = 0.0;
        for (int n = 0; n < 14; n++) { float f = float(n) / 13.0, w = 1.0 - f * 0.7;
            sum += src((pos[i] + rot(a + f * 1.1) * d) / vec2(A, 1.0)) * w; total += w; }
        col = mix(col, sum / total, k);
    }
    col *= 1.0 - p_darken;

    float sd = 1e3, soft = 0.0;                          // the shadows, which merge when holes touch
    for (int i = 0; i < all_count; i++) if (all_type[i] < 0.5) {
        float e = length(P - pos[i]) - siz[i] * sat(all_strength[i] * 3.0), k = siz[i] * 0.8;
        float h = sat(0.5 + 0.5 * (e - sd) / k); sd = mix(e, sd, h) - k * h * (1.0 - h); soft = max(soft, siz[i]);
    }
    float open_ = soft > 0.0 ? smoothstep(-0.035 * soft, 0.035 * soft, sd) : 1.0;
    col *= open_;

    vec3 light = vec3(0.0), front = vec3(0.0);
    for (int i = 0; i < all_count; i++) for (int j = i + 1; j < all_count; j++) {      // streams of matter
        float apart = length(pos[i] - pos[j]), reach = (siz[i] + siz[j]) * 5.0;
        float k = 1.0 - smoothstep(reach * 0.55, reach, apart);
        if (k <= 0.0) continue;
        int from_i = i, to = j;                          // the smaller one is eaten; a white hole always feeds
        bool white_i = all_type[i] > 0.5 && all_type[i] < 1.5, white_j = all_type[j] > 0.5 && all_type[j] < 1.5;
        bool swap_ = white_i != white_j ? white_j
                   : siz[j] != siz[i] ? siz[j] < siz[i] : pos[j].x + pos[j].y * 0.001 < pos[i].x + pos[i].y * 0.001;
        if (swap_) { from_i = j; to = i; }
        vec2 a0 = pos[from_i], a2 = pos[to], a1 = (a0 + a2) * 0.5 + vec2(-(a2 - a0).y, (a2 - a0).x) * 0.38;
        float best = 1e3, at = 0.0; vec2 before = a0;
        for (int n = 1; n <= 18; n++) {
            float s = float(n) / 18.0; vec2 q = mix(mix(a0, a1, s), mix(a1, a2, s), s), e = q - before, v = P - before;
            float h = sat(dot(v, e) / max(dot(e, e), 1e-6)), dist = length(v - e * h);
            if (dist < best) { best = dist; at = (float(n - 1) + h) / 18.0; }
            before = q;
        }
        float wide = mix(siz[from_i], siz[to], at) * (0.42 - 0.24 * sin(at * PI));
        float gas = 0.25 + 1.6 * pow(noise(vec2(at * apart * 26.0 - all_t_spin[0] * 9.0 - u_time * 1.2, best / wide * 2.5)), 2.0);
        light += mix(all_color[from_i], all_color[to], at) * exp(-best * best / (wide * wide)) * gas * k
                 * (all_disk[from_i] + all_disk[to]) * 0.45 * open_;
    }

    for (int i = 0; i < all_count; i++) {
        float R = siz[i], glow = all_disk[i] * all_strength[i]; vec3 tint = all_color[i];
        vec2 d = P - pos[i]; float r = max(length(d), 1e-4), x = r / R, turn = all_t_spin[i];
        if (all_type[i] < 0.5) {
            vec2 q = rot(0.22) * d / R;
            vec2 flat_ = vec2(q.x, q.y * 3.3); float rr = length(flat_), a = atan(flat_.y, flat_.x);
            float side = 1.0 - 0.55 * flat_.x / max(rr, 0.001);                    // the side coming towards us is brighter
            vec3 hot = mix(tint, vec3(1.0), 0.55 * exp(-max(rr - 1.6, 0.0) * 1.8));
            float lift = smoothstep(0.0, 0.45, -q.y / max(x, 0.001));
            // the disk itself: the near half passes in front of the hole, the far half hides behind it
            float near_half = smoothstep(-0.06, 0.06, q.y);
            vec3 flat_light = hot * disk_ring(rr) * (0.35 + 1.5 * disk_gas(a, rr, turn)) * side * glow;
            front += flat_light * near_half;
            light += flat_light * (1.0 - near_half) * (1.0 - lift) * open_;
            // light from the far half is bent towards us both ways: a tall arch over the top
            // and a narrower one underneath the hole
            float ga = atan(q.y, q.x);
            float high = 1.55 + (x - 1.14) * 2.3;
            float over = lift * smoothstep(1.05, 1.16, x) * exp(-max(x - 1.45, 0.0) * 5.0);
            light += mix(tint, vec3(1.0), 0.4 * exp(-max(high - 1.6, 0.0) * 1.8)) * over * (0.35 + 1.5 * disk_gas(ga, high, turn)) * (1.0 - 0.45 * cos(ga)) * glow * open_;
            float low = 1.55 + (x - 1.1) * 3.6;
            float under = smoothstep(0.0, 0.45, q.y / max(x, 0.001)) * smoothstep(1.04, 1.12, x) * exp(-max(x - 1.3, 0.0) * 7.0)
                        * (1.0 - near_half * sat(disk_ring(rr) * 1.3));              // the near disk is in front of it
            light += mix(tint, vec3(1.0), 0.4 * exp(-max(low - 1.6, 0.0) * 1.8)) * under * (0.35 + 1.5 * disk_gas(-ga, low, turn)) * (1.0 - 0.45 * cos(ga)) * glow * open_;
            float ring = max(sd, 0.0) / R;
            vec2 flat_d = rot(0.22) * d;
            for (int n = 0; n < 22; n++) {                           // lumps of matter spiralling in
                float fn = float(n) + float(i) * 31.0, life = fract(hash11(fn) + turn * (0.12 + 0.1 * hash11(fn + 1.0)));
                float orbit_ = R * mix(3.8, 1.25, life), angle = hash11(fn + 2.0) * TAU + turn * 9.0 / pow(orbit_ / R, 1.2);
                float fade = sin(life * PI) * glow * sat(all_spin[i] * 4.0);
                for (int m = 0; m < 4; m++) {                        // each leaves a short tail
                    float an = angle - float(m) * 0.09;
                    vec2 at = vec2(cos(an), sin(an) * 0.34) * orbit_;
                    float hidden = at.y < 0.0 ? smoothstep(0.98, 1.1, x) : 1.0;
                    vec2 e = flat_d - at; float size = R * R * 0.0022 * (1.0 - float(m) * 0.2);
                    light += mix(tint, vec3(1.0), 0.5) * exp(-dot(e, e) / size) * fade * hidden * (1.0 - float(m) * 0.22);
                }
            }
            light += mix(tint, vec3(1.0), 0.6) * exp(-abs(length(d) / R - 1.055) * 32.0) * 0.85 * glow * open_ * step(ring, 0.5);
        } else if (all_type[i] < 1.5) {                              // white hole: pours everything out
            float a = atan(d.y, d.x), spin = turn * 2.0;
            float rays = pow(anoise(a + spin * 0.15, 11.0, x * 0.7 - u_time * 1.6), 3.0) * 1.8 + pow(anoise(a - x * 0.6 - spin, 4.0, x * 2.0 - u_time * 2.4), 2.0);
            float halo = exp(-max(x - 1.0, 0.0) * 1.7);
            light += tint * (halo * (0.45 + rays) + rays * exp(-x * 0.35) * 0.3) * glow * sat(all_strength[i] * 2.0);
            light += mix(tint, vec3(1.0), 0.6) * exp(-abs(x - 1.06) * 16.0) * glow;
            for (int n = 0; n < 40; n++) { float fn = float(n), life = fract(hash11(fn + float(i) * 7.0) + u_time * (0.35 + 0.3 * hash11(fn + 2.0))), an = hash11(fn + 5.0) * TAU + life * 1.2;
                vec2 at = vec2(cos(an), sin(an)) * R * (1.0 + life * 4.5); light += mix(tint, vec3(1.0), 0.4) * exp(-dot(d - at, d - at) / (R * R * 0.004)) * (1.0 - life) * all_strength[i]; }
        } else {                                                     // wormhole: a window into a swirling tunnel
            float a = atan(d.y, d.x), depth = 0.45 / max(x, 0.06), twist = a + depth * 1.3 + turn * 2.0;
            vec3 inside = src(vec2(0.5) + vec2(cos(twist), sin(twist)) * fract(depth * 0.45 + u_time * 0.25) * 0.45).brg * 0.7;
            inside += tint * (pow(anoise(twist, 4.0, depth * 2.5 - u_time * 2.0), 3.0) * 2.0) * all_disk[i];
            inside *= smoothstep(0.05, 0.5, x); inside += vec3(1.0) * exp(-x * x * 30.0) * 0.8;
            col = mix(col, inside, smoothstep(1.03, 0.95, x) * all_strength[i]);
            light += tint * (exp(-abs(x - 1.0) * 9.0) * 1.2 + exp(-abs(x - 1.0) * 2.5) * 0.35) * (0.7 + 0.6 * anoise(a - turn * 4.0, 6.0, x)) * glow;
        }
    }
    vec3 under = tex(uv);
    col = blend_light(col, light + front, under);
    for (int i = 0; i < all_count; i++) if (all_type[i] > 0.5 && all_type[i] < 1.5)          // the white core
        col = mix(col, vec3(1.0), smoothstep(1.08, 0.82, length(P - pos[i]) / siz[i]) * all_strength[i]);
    return mix(under, col, p_opacity);
}
