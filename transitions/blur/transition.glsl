vec4 transition(vec2 uv, float t) {
    float r = (1.0 - abs(t * 2.0 - 1.0)) * p_amount;
    vec4 a = vec4(0.0), b = vec4(0.0);
    for (int i = 0; i < 32; i++) {
        float k = sqrt((float(i) + 0.5) / 32.0), an = float(i) * 2.39996323;
        vec2 o = vec2(cos(an) * u_res.y / u_res.x, sin(an)) * k * r;
        a += from(uv + o); b += to(uv + o);
    }
    return mix(a, b, smoothstep(0.2, 0.8, t)) / 32.0;
}
