// two doors swing open onto the new picture (or close it over the old one)
vec4 doors(vec2 uv, float e, vec4 inside, bool closing) {
    float angle = e * 1.5707963, ca = cos(angle), sa = sin(angle);
    float side = uv.x < 0.5 ? 0.0 : 1.0;
    float x = side == 0.0 ? uv.x : 1.0 - uv.x;       // from the hinge
    float eye = 2.0;
    float u = x - 0.5;
    // a point at distance w from the hinge is drawn at (w cos a - 0.5) * scale + 0.5
    float w = (u * (eye + 0.0) + 0.5 * eye) / max(ca * eye - u * sa, 1e-4);
    float scale = eye / (eye + w * sa);
    float y = (uv.y - 0.5) / scale + 0.5;
    if (e < 0.9999 && w >= 0.0 && w <= 0.5 && y >= 0.0 && y <= 1.0) {
        vec2 q = vec2(side == 0.0 ? w : 1.0 - w, y);
        vec4 door = closing ? to(q) : from(q);
        door.rgb *= 1.0 - 0.65 * sa;
        return layer_over(door, inside);
    }
    return inside;
}
vec4 transition(vec2 uv, float t) {
    float e = t * t * (3.0 - 2.0 * t);
    if (p_direction == 0) {
        vec4 behind = to_in((uv - 0.5) / (0.8 + 0.2 * e) + 0.5);
        behind.rgb *= 0.4 + 0.6 * e;
        return doors(uv, e, behind, false);
    }
    vec4 behind = from_in((uv - 0.5) / (1.0 - 0.2 * e) + 0.5);
    behind.rgb *= 1.0 - 0.6 * e;
    return doors(uv, 1.0 - e, behind, true);
}
