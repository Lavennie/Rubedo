"""The blossom of the loading screen and the icon: a low-poly violet seen from the side, projected from a 3D mesh."""
import math, numpy as np

def rot(axis, a):
    c, s = math.cos(a), math.sin(a); i, j = [(1,2),(2,0),(0,1)]["xyz".index(axis)]
    m = np.eye(3); m[i,i]=c; m[j,j]=c; m[i,j]=-s; m[j,i]=s; return m

# a violet in its own space: it opens towards +z, y is up
#        angle  length width cup   curl  lift  layer
PETALS = [( 28,  1.08, 0.60, 0.62, 0.10, 0.02, -0.10),   # upper right
          (-30,  1.12, 0.62, 0.55, 0.14, 0.02, -0.04),   # upper left
          ( 98,  1.00, 0.54, 0.78,-0.05, 0.00,  0.03),   # side
          (-98,  1.00, 0.54, 0.78,-0.05, 0.00,  0.07),   # side
          (180,  1.18, 0.76, 0.50, 0.30, 0.00,  0.12)]   # lip

def petal(angle, length, width, cup, curl, lift, layer, nu=8, nv=6):
    P = np.zeros((nu+1, nv+1, 3))
    for i in range(nu+1):
        u = i/nu
        for j in range(nv+1):
            v = j/nv*2-1
            # round, slightly notched outline: narrow claw, broad tip
            w = width*(0.10 + 0.90*math.sin(min(1.0, u*0.80)*math.pi*0.5)**1.3) * (1 - max(0,u-0.72)**2*5.5)
            tip = 1 - 0.20*v*v - 0.07*max(0, 1-abs(v)*3)
            y = length*u*(tip if i else 1)
            x = w*v
            z = layer*min(1,u*3) + cup*u**1.6 - curl*u**4*1.6 + 0.30*(v*v)*w + lift
            P[i,j] = x, y, z
    return P @ rot("z", math.radians(angle)).T

def spur(n=7, m=8):
    """The violet's spur: a short tapering horn behind the blossom."""
    P = np.zeros((n+1, m+1, 3))
    for i in range(n+1):
        u = i/n
        c = np.array([0, -0.10 - 0.30*u*u, -0.02 - 0.72*u])
        r = 0.17*(1-u)**0.6 + 0.012
        for j in range(m+1):
            a = j/m*2*math.pi
            P[i,j] = c + r*np.array([math.cos(a), math.sin(a), 0])
    return P

RAMP = [(0,(58,4,14)),(0.3,(112,8,28)),(0.55,(172,14,40)),(0.78,(226,38,64)),(1,(255,120,132))]
def ramp(t):
    t = min(1,max(0,t))
    for (a,ca),(b,cb) in zip(RAMP,RAMP[1:]):
        if t <= b:
            k=(t-a)/(b-a); return tuple(round(ca[n]+(cb[n]-ca[n])*k) for n in range(3))
    return RAMP[-1][1]
def hexc(c): return "#%02x%02x%02x" % tuple(c)

def mesh_svg(yaw=48, pitch=22, roll=-14, box=(72, 98, 408, 366), cells=(8, 6), wire=1.0, rim_width=1.7, glow=0.0, rim_color='#ff8f9a'):
    """SVG polygons of the blossom, fitted into `box`. Fewer `cells` per petal give a coarser mesh for small
    pictures; `wire` 0 leaves out the mesh lines, `glow` brightens the whole blossom."""
    view = rot("z", math.radians(roll)) @ rot("x", math.radians(pitch)) @ rot("y", math.radians(-yaw))
    light = np.array([-0.45, 0.65, 0.62]); light /= np.linalg.norm(light)
    CAM = 4.2
    grids = [(petal(*p, nu=cells[0], nv=cells[1]), 0.0, False) for p in PETALS]
    grids.append((spur(max(3, cells[0] - 1), max(5, cells[1] + 2)), -0.12, True))
    tris = []
    rng = np.random.default_rng(7)
    for gi, (P, tone, is_spur) in enumerate(grids):
        Q = P @ view.T
        nu, nv = Q.shape[0]-1, Q.shape[1]-1
        for i in range(nu):
            for j in range(nv):
                a,b,c,d = (i,j),(i+1,j),(i+1,j+1),(i,j+1)
                pair = ((a,b,c),(a,c,d)) if (i+j)%2 else ((a,b,d),(b,c,d))
                for t in pair:
                    pts = np.array([Q[k] for k in t])
                    n = np.cross(pts[1]-pts[0], pts[2]-pts[0]); L = np.linalg.norm(n)
                    if L < 1e-7: continue
                    n /= L
                    if n[2] < 0: n = -n
                    u = sum(k[0] for k in t)/3/nu
                    lit = 0.24 + 0.55*max(0, n @ light) + 0.16*(u if not is_spur else 0.3) + tone + rng.uniform(-0.035,0.035)
                    depth = pts[:,2].mean()
                    pr = [(p[0]*CAM/(CAM-p[2]), -p[1]*CAM/(CAM-p[2])) for p in pts]
                    edge = [k for k in ((t[0],t[1]),(t[1],t[2]),(t[2],t[0]))
                            if not is_spur and ((k[0][1]==k[1][1] and k[0][1] in (0,nv)) or (k[0][0]==k[1][0]==nu))]
                    rim = [[pr[t.index(k[0])], pr[t.index(k[1])]] for k in edge]
                    tris.append((depth, pr, lit, rim))
    tris.sort(key=lambda t: t[0])
    every = np.array([p for t in tris for p in t[1]])
    low, high = every.min(0), every.max(0)
    size = min((box[2]-box[0])/(high[0]-low[0]), (box[3]-box[1])/(high[1]-low[1]))
    shift = np.array([(box[0]+box[2])/2, (box[1]+box[3])/2]) - size*(low+high)/2
    fit = lambda p: tuple(size*np.asarray(p)+shift)
    tris = [(d, [fit(p) for p in pr], lit, [[fit(a), fit(b)] for a, b in rim]) for d, pr, lit, rim in tris]
    out = []
    for depth, pr, lit, rim in tris:
        fill = ramp(lit + glow); line = ramp(lit + glow + 0.34) if wire else fill
        out.append('<polygon points="%s" fill="%s" stroke="%s" stroke-width="%.2f" stroke-linejoin="round"/>'
                   % (" ".join("%.2f,%.2f"%p for p in pr), hexc(fill), hexc(line), wire or rim_width * 0.2))
        for (p,q) in rim:
            out.append('<path d="M%.2f,%.2f L%.2f,%.2f" stroke="%s" stroke-width="%.2f" stroke-linecap="round"/>'
                       % (*p, *q, rim_color, rim_width))
    return "".join(out)
