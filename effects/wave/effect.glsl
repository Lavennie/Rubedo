vec3 effect(vec2 uv) {
    float a = radians(p_angle); vec2 dir = vec2(cos(a), sin(a)), p = uv * u_res;
    float x = dot(p, dir) * TAU / (p_wavelength * u_scale) - TAU * t_speed;
    float pin = mix(1.0, sat(dot(uv - 0.5, dir) + 0.5), p_pin);
    return src(uv + vec2(-dir.y, dir.x) * sin(x) * p_amplitude * u_scale * pin / u_res);
}
