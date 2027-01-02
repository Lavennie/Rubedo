// a swirling hole opens on the new picture
vec4 transition(vec2 uv, float t) {
    float asp = u_res.x / u_res.y;
    vec2 p = (uv - 0.5) * vec2(asp, 1.0);
    float r = length(p), far = length(vec2(asp, 1.0)) * 0.5;
    float a = atan(p.y, p.x);
    float radius = pow(t, 1.5) * (far + 0.18);
    float wave = (noise(vec2(a * 5.0 + t * 20.0, t * 8.0)) - 0.5) * 0.05 * sin(3.14159265 * t);
    float d = r - radius - wave;
    float pull = exp(-max(d, 0.0) * 6.0) * sin(3.14159265 * t);
    vec2 s = rot(pull * p_twist) * p * (1.0 + pull * 0.4);
    vec4 old = from(s / vec2(asp, 1.0) + 0.5);
    vec4 fresh = to_in((uv - 0.5) / mix(0.55, 1.0, t) + 0.5);
    vec4 deep = layer_over(fresh, to(uv) * vec4(vec3(0.3), 1.0));
    deep = mix(deep, to(uv), smoothstep(0.6, 1.0, t));
    float m = t <= 0.001 ? 0.0 : smoothstep(2.0 / u_res.y, -2.0 / u_res.y, d);
    vec4 col = mix(old, deep, mix(m, 1.0, smoothstep(0.93, 1.0, t)));
    float ring = exp(-abs(d) * 45.0) * sin(3.14159265 * t);
    float arms = 0.6 + 0.4 * sin(a * 7.0 - log(r + 0.05) * 12.0 + t * 25.0);
    col.rgb += (p_glow * ring * (0.8 + arms) + vec3(pow(ring, 3.0))) * sat(col.a + ring);
    col.a = sat(col.a + ring);
    return col;
}
