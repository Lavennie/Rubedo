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

vec3 effect(vec2 uv) {
    vec2 p = uv * vec2(aspect(), 1.0); vec3 col = tex(uv); float g = p_grow > 0.0 ? sat(u_time / p_grow) : 1.0;
    for (int i = 0; i < p_count; i++) {
        float f = float(i); vec2 h = hash22(vec2(f, 11.0)), o, dir;
        int side = p_edge == 0 ? i % 4 : p_edge == 1 ? 0 : p_edge == 2 ? 1 : p_edge == 3 ? 2 + i % 2 : 4;
        float x = fract(f * 0.618 + 0.13);
        if (side == 0) { o = vec2(x * aspect(), 1.02); dir = vec2(0.0, -1.0); }
        else if (side == 1) { o = vec2(x * aspect(), -0.02); dir = vec2(0.0, 1.0); }
        else if (side == 2) { o = vec2(-0.02, x); dir = vec2(1.0, 0.0); }
        else if (side == 3) { o = vec2(aspect() + 0.02, x); dir = vec2(-1.0, 0.0); }
        else { o = vec2((i % 2) == 0 ? -0.02 : aspect() + 0.02, ((i / 2) % 2) == 0 ? -0.02 : 1.02);
               dir = normalize(vec2(aspect() * 0.5, 0.5) - o + (h - 0.5) * 0.9); }
        dir = rot((h.x - 0.5) * 1.1) * dir;
        float L = p_length * (0.55 + 0.75 * h.y), reach = L * sat(g * 1.4 - h.x * 0.4);
        vec2 q = p - o; float s = dot(q, dir), t = dot(q, vec2(-dir.y, dir.x));
        if (s < -0.08 || s > reach + 0.08 || abs(t) > 0.2) continue;
        float bend = sin(s * 11.0 + h.x * 20.0) * 0.04 * sat(s * 5.0) + sin(t_sway * 2.0 + f) * 0.02 * s / L;
        float w = 0.008 * p_width * (1.0 - sat(s / max(reach, 0.001)) * 0.8);
        float d = length(vec2(t - bend, max(max(-s, s - reach), 0.0)));
        col = mix(col, p_color * (0.75 + 0.5 * sat(0.5 - (t - bend) / w)), sat((w - d) * u_res.y + 0.5));
        for (int k = 0; k < 9; k++) {
            float at = (float(k) + 0.6) / 9.0 * L; vec2 r = hash22(vec2(f, float(k)));
            if (at > reach) break;
            float born = sat((reach - at) * 12.0), flip = (k % 2) == 0 ? 1.0 : -1.0;
            float b = sin(at * 11.0 + h.x * 20.0) * 0.04 * sat(at * 5.0) + sin(t_sway * 2.0 + f) * 0.02 * at / L;
            vec2 e = vec2(s - at, t - b);
            if (r.x < p_leaves) {
                vec2 lf = rot(flip * (0.8 + 0.3 * sin(t_sway * 3.0 + r.y * 9.0))) * e - vec2(0.028, 0.0) * born;
                float sz = 0.03 * born * (0.6 + r.y * 0.7) * p_width;
                float ld = max(length(lf - vec2(0.0, sz * 0.62)), length(lf + vec2(0.0, sz * 0.62))) - sz;
                col = mix(col, p_leaf * (0.78 + 0.4 * sat(lf.y / sz + 0.5)) * (1.0 - 0.25 * gl(lf.y, sz * 0.07)), ink(ld) * step(0.001, sz));
            }
            if (r.y < p_flowers) {
                float sz = 0.026 * sat(born * 1.6 - 0.6) * p_width; vec2 fp = e + vec2(0.0, flip * 0.012);
                if (sz > 0.0 && dot(fp, fp) < sz * sz * 2.0) { vec3 sp = sprite(5, rot(r.x * 6.0) * fp / sz, 1.4 / (sz * u_res.y), r.x, u_time);
                    col = mix(col, mix(p_bloom, vec3(1.0, 0.85, 0.3), sp.y) * sp.z, sp.x); }
            }
        }
    }
    return col;
}
