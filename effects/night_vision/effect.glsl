vec3 effect(vec2 uv) {
    float l = pow(sat(luma(tex(uv)) * p_gain), 0.85);
    l += (hash21(uv * u_res + fract(u_time) * 913.0) - 0.5) * p_noise * 0.6;
    l *= 0.93 + 0.07 * sin(uv.y * u_res.y * PI);
    l *= 1.0 - p_tube * smoothstep(0.35, 0.75, length(rel(uv, vec2(0.5))) );
    return p_tint * sat(l) + vec3(sat(l - 0.8));
}
