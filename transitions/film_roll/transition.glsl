// the pictures run past like frames of film
vec4 transition(vec2 uv, float t) {
    float e = t * t * (3.0 - 2.0 * t);
    float n = floor(p_frames + 0.5), gap = 1.12;
    float side = p_direction == 0 ? 1.0 : -1.0;
    float shrink = 1.0 - 0.14 * sin(3.14159265 * e);
    vec2 q = (uv - 0.5) / shrink + 0.5;
    float pos = (q.y - 0.5) * side + e * n * gap;
    float index = floor(pos / gap + 0.5);
    float local = (pos - index * gap) * side + 0.5;
    float framed = sat((1.0 - shrink) * 20.0);
    float strip = step(-0.07, q.x) * step(q.x, 1.07) * framed;
    vec4 film = vec4(0.05, 0.04, 0.05, 1.0) * strip;
    float hole = step(abs(abs(q.x - 0.5) - 0.535), 0.018) * step(abs(fract(pos * 12.0) - 0.5), 0.25);
    film.rgb += vec3(0.7) * hole * strip;
    if (q.x < 0.0 || q.x > 1.0 || local < 0.0 || local > 1.0) return film;
    bool second = mod(index, 2.0) > 0.5;
    if (index >= n - 0.5) second = true;
    if (index <= 0.5) second = false;
    vec2 s = vec2(q.x, local);
    vec4 col = second ? to(s) : from(s);
    col.rgb *= 1.0 - 0.25 * sin(3.14159265 * e) * abs(local - 0.5);
    return col;
}
