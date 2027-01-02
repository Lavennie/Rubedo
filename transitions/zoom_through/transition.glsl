// flies into the old picture and arrives in the new one
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y, e = t * t * (3.0 - 2.0 * t);
    float blur = sin(3.14159265 * e) * 0.16;
    vec4 a = vec4(0.0), b = vec4(0.0);
    for (int i = 0; i < 20; i++) {
        float j = 1.0 - blur * float(i) / 19.0;
        vec2 p = (uv - 0.5) * vec2(asp, 1.0) * j;
        vec2 pa = rot(p_spin * 3.14159265 * e) * p / (1.0 + e * p_amount);
        vec2 pb = rot(p_spin * 3.14159265 * (e - 1.0)) * p * (1.0 + (1.0 - e) * p_amount * 0.35);
        pa = pa / vec2(asp, 1.0) + 0.5;
        pb = pb / vec2(asp, 1.0) + 0.5;
        a += from(pa);
        b += to(1.0 - abs(1.0 - mod(pb, 2.0)));
    }
    return mix(a, b, smoothstep(0.35, 0.65, e)) / 20.0;
}
