float seg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; return length(pa - ba * sat(dot(pa, ba) / max(dot(ba, ba), 1e-8))); }
float gl(float d, float w) { return exp(-d * d / (w * w)); }
float ink(float d) { return sat(0.5 - d * u_res.y); }                       // filled where d < 0
float stroke(float d, float w) { return sat((w - abs(d)) * u_res.y + 0.5); }   // line of half width w
float moment(float dur, float every) { float t = every > 0.0 ? mod(u_time, every) : u_time; return t / max(dur, 0.001); }
float poly_sd(vec2 p, float n, float r) { float a = atan(p.x, -p.y), k = TAU / n; return cos(floor(0.5 + a / k) * k - a) * length(p) - r; }
float star_sd(vec2 p, float n, float r, float inner) {
    float k = PI / n, a = mod(atan(p.x, -p.y), 2.0 * k) - k; vec2 q = length(p) * vec2(cos(a), abs(sin(a)));
    vec2 A = vec2(r, 0.0), B = inner * vec2(cos(k), sin(k)), e = B - A, w = q - A;
    float d = length(w - e * sat(dot(w, e) / dot(e, e)));
    return d * sign(e.x * w.y - e.y * w.x) * -1.0;
}

float near_e, near_side, near_id, near_width;       // the nearest crack found so far

// a straight piece of crack, tapering from wa to wb; only the part up to `front` has opened
void piece(vec2 q, vec2 a, vec2 b, float wa, float wb, float from_, float front, float id) {
    float len = length(b - a);
    if (from_ >= front || len < 1e-5) return;
    float open_ = sat((front - from_) / len);
    vec2 e = (b - a) * open_, v = q - a;
    float h = sat(dot(v, e) / max(dot(e, e), 1e-9)), d = length(v - e * h);
    float w = mix(wa, mix(wa, wb, open_), h) * sat((front - from_ - h * len * open_) * 25.0 + 0.15);
    if (d - w < near_e) { near_e = d - w; near_side = sign(e.x * v.y - e.y * v.x); near_id = id; near_width = w; }
}

vec3 effect(vec2 uv) {
    vec2 p = uv * vec2(aspect(), 1.0), c = vec2(p_center_x * aspect(), p_center_y), q = p - c;
    float k = sat((u_time - p_start) / p_duration); vec3 col = tex(uv);
    if (k <= 0.0) return col;
    float r = length(q), front = p_radius * 1.25 * (1.0 - pow(1.0 - k, 2.0));
    if (r > p_radius * 1.3 + 0.05) return col;
    near_e = 1e3; near_side = 1.0; near_id = 0.0; near_width = 0.0;
    int rays = int(clamp(6.0 + 5.0 * p_density, 6.0, 20.0));
    float W = 0.0035 * p_width;
    const int K = 8;
    vec2 first[K + 1], before[K + 1];
    for (int i = 0; i <= rays; i++) {
        vec2 now[K + 1];
        now[0] = vec2(0.0);
        if (i == rays) { for (int j = 0; j <= K; j++) now[j] = first[j]; }
        else {
            vec2 h = hash22(vec2(float(i), 7.0));
            float a0 = (float(i) + 0.75 * (h.x - 0.5)) / float(rays) * TAU, along = 0.0;
            float reach = p_radius * (0.55 + 0.55 * h.y);
            for (int j = 1; j <= K; j++) {
                vec2 g = hash22(vec2(float(i) * 13.0 + float(j), 3.0));
                float a = a0 + (g.x - 0.5) * 1.15, step_ = reach / float(K) * (0.45 + 1.1 * g.y);
                now[j] = now[j - 1] + vec2(cos(a), sin(a)) * step_;
                float wa = W * pow(1.0 - float(j - 1) / float(K), 0.7) * 1.25 + 0.0004, wb = W * pow(1.0 - float(j) / float(K), 0.7) * 1.25 + 0.0002;
                piece(q, now[j - 1], now[j], wa, wb, along, front, float(i));
                along += step_;
                vec2 b = hash22(vec2(float(i) * 31.0 + float(j), 11.0));
                if (b.x < 0.22 * p_density && j < K) {                       // a side crack splits off
                    vec2 at = now[j]; float ba = a + (b.y > 0.5 ? 1.0 : -1.0) * (0.5 + 0.7 * fract(b.y * 7.0)), bw = wb * 0.65, gone = along;
                    for (int m = 0; m < 3; m++) {
                        ba += (hash11(float(i * 97 + j * 7 + m)) - 0.5) * 1.3;
                        float bl = step_ * (0.75 - 0.15 * float(m));
                        vec2 to = at + vec2(cos(ba), sin(ba)) * bl;
                        piece(q, at, to, bw, bw * 0.55, gone, front, float(i) + 40.0);
                        at = to; gone += bl; bw *= 0.55;
                    }
                }
            }
        }
        if (i == 0) for (int j = 0; j <= K; j++) first[j] = now[j];
        else for (int j = 1; j < K - 1; j++) {                               // cracks running across, between two rays
            vec2 g = hash22(vec2(float(i % rays) * 5.0 + float(j), 23.0));
            float chance = (p_material == 1 ? 0.75 : 0.5) - 0.06 * float(j);
            if (g.x > chance) continue;
            vec2 a = before[j], b = now[j + (g.y > 0.7 ? 1 : 0)], mid = mix(a, b, 0.5) * (0.86 + 0.24 * g.y);
            float w = W * 0.55 * (1.0 - float(j) / float(K)) + 0.0003, from_ = length(a) * 1.1;
            piece(q, a, mid, w, w * 0.8, from_, front, float(i) + 80.0 + float(j));
            piece(q, mid, b, w * 0.8, w, from_ + length(mid - a), front, float(i) + 80.0 + float(j));
        }
        for (int j = 0; j <= K; j++) before[j] = now[j];
    }
    float px = 1.0 / u_res.y;
    float m = sat(0.5 - near_e / px) * sat(near_width / (px * 0.45));
    float near = sat(1.0 - r / max(p_radius, 0.05));
    float opened = sat((front - r) * 12.0);
    float wide = exp(-max(near_e, 0.0) / (0.008 * p_width)) * opened;
    float a = atan(q.y, q.x);
    float shard = floor((a / TAU + 0.5) * float(rays)) + 37.0 * floor(r / max(p_radius, 0.05) * 3.0 + noise(vec2(a * 3.0, 1.0)));
    vec2 off = (hash22(vec2(shard, 4.0)) - 0.5) * 0.022 * near * opened;
    float lip = sat(0.5 - (near_e - 1.6 * px) / px) * (1.0 - m) * opened * sat(near_width / (px * 0.6));   // the edge beside a crack
    if (p_material == 0) {                                                  // glass: a bright edge on one side, dark on the other
        col = src(uv + off);
        col *= 1.0 + 0.09 * (hash11(shard) - 0.5) * opened * sat(near * 3.0);
        col = mix(col, vec3(0.02, 0.03, 0.05), lip * step(near_side, 0.0) * 0.8);
        col = mix(col, vec3(1.0), lip * step(0.0, near_side) * 0.85);
        col = mix(col, vec3(0.86, 0.93, 0.98), m * 0.95);
        col = mix(col, vec3(1.0), exp(-r * r / (0.0009 * p_width)) * opened * 0.8);
    } else if (p_material == 1) {                                           // dry ground with fire underneath
        col = src(uv + off * 0.4) * (1.0 - wide * 0.5);
        float heat = 0.8 + 0.2 * sin(u_time * 3.0 - r * 14.0);
        col = mix(col, vec3(0.03, 0.01, 0.0), sat(0.5 - (near_e - near_width * 1.6 - 1.5 * px) / px) * opened);
        col = screen(col, p_color * (m * 1.3 + wide * 0.35) * heat);
        col = mix(col, vec3(1.0, 0.96, 0.75), sat(0.5 - (near_e + near_width * 0.6) / px) * near * m);
    } else if (p_material == 2) {                                           // ice
        col = mix(src(uv + off), vec3(0.65, 0.84, 1.0), (0.14 + 0.2 * fbm(p * 40.0)) * near * opened);
        col = mix(col, vec3(0.04, 0.2, 0.42), lip * step(near_side, 0.0) * 0.85);
        col = mix(col, vec3(0.93, 0.99, 1.0), sat(m + lip * step(0.0, near_side) * 0.6));
        col += vec3(0.35, 0.6, 0.9) * wide * 0.22;
        col += step(0.988, hash21(floor(p * 260.0))) * near * opened * 0.6;
    } else {                                                                // reality itself splits open
        float gap = sat(0.5 - (near_e - near_width * 2.2 * near) / px) * opened * sat(near_width / (px * 0.45));
        vec3 voidc = vec3(0.02, 0.0, 0.05) + p_color * fbm(p * 6.0 + u_time * 0.4) * 0.7 + step(0.993, hash21(floor(p * 200.0)));
        col = src(uv + off * 2.0);
        col = screen(col, p_color * exp(-max(near_e, 0.0) / 0.012) * 0.8 * opened);
        col = mix(col, voidc, gap);
        col = mix(col, mix(p_color, vec3(1.0), 0.6), sat(1.0 - abs(near_e - near_width * 2.2 * near) / (1.5 * px)) * opened * sat(near_width / (px * 0.6)));
    }
    return col;
}
