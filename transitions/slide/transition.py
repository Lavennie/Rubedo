import numpy as np


def apply(a, b, t, p):
    axis = 1 if p["direction"] < 2 else 0
    n = a.shape[axis]
    t = t * t * (3 - 2 * t)
    shift = int(round(t * n))
    if p["direction"] in (0, 2):         # towards smaller coordinates
        both = np.concatenate((a, b), axis=axis)
        cut = range(shift, shift + n)
    else:
        both = np.concatenate((b, a), axis=axis)
        cut = range(n - shift, 2 * n - shift)
    return np.take(both, cut, axis=axis)
