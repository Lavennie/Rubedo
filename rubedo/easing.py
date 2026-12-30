"""Speed curves for moving masks: progress 0..1 in, progress out."""


def ease(kind, u, start_slope=1.0, end_slope=1.0):
    if kind == "flow":          # Hermite with the given end speeds (<= 3 keeps it forward)
        m0, m1 = min(start_slope, 3.0), min(end_slope, 3.0)
        u2, u3 = u * u, u * u * u
        return (u3 - 2 * u2 + u) * m0 + (-2 * u3 + 3 * u2) + (u3 - u2) * m1
    if kind == "ease_in":
        return u * u
    if kind == "ease_out":
        return u * (2 - u)
    if kind == "ease_in_out":
        return u * u * (3 - 2 * u)
    if kind == "overshoot":     # goes a little past the target and settles
        v = u - 1
        return 1 + v * v * (2.70158 * v + 1.70158)
    if kind == "bounce":
        n, d = 7.5625, 2.75
        if u < 1 / d:
            return n * u * u
        if u < 2 / d:
            u -= 1.5 / d
            return n * u * u + 0.75
        if u < 2.5 / d:
            u -= 2.25 / d
            return n * u * u + 0.9375
        u -= 2.625 / d
        return n * u * u + 0.984375
    return u
