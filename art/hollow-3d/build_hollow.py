"""Builds the Hollow: an eyeless, stooping thing with a long vertical gape and arms to its shins.
Sculpted mesh, teeth, nails, rig, baked skin, previews, .blend and .glb.
Run: blender --background --factory-startup --python build_hollow.py -- <output folder>
Units are metres. Z is up and it faces -Y (+Z in Godot). Bone names match the grinning
monster's (art/monster-3d), plus finger4 and toe4, so the game's TallBody drives either."""
import bpy, sys, os, math, time
import numpy as np
import openvdb as vdb
from mathutils import Vector, Matrix

OUT = sys.argv[sys.argv.index("--") + 1]
os.makedirs(OUT, exist_ok=True)
T0 = time.time()
def log(*a): print(f"[{time.time()-T0:6.1f}s]", *a, flush=True)
rng = np.random.default_rng(1313)
V = lambda *a: np.array(a, dtype=float)
unit = lambda v: v / np.linalg.norm(v)

VOX, BAND, SKIN_TRIS, TEX = 0.0028, 0.05, 52000, 4096
if os.environ.get("HOLLOW_QUICK"): VOX, TEX = 0.004, 1024      # draft: coarser, faster
LO, HI = V(-.72, -.50, -.03), V(.72, .32, 2.70)
SHAPE = tuple(np.ceil((HI - LO) / VOX).astype(int))
F = np.full(SHAPE, BAND, np.float32)

# ---------- distance field helpers (as in build_monster.py) ----------
def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)
def region(lo, hi):
    i0 = np.clip(np.floor((lo - LO) / VOX).astype(int), 0, SHAPE)
    i1 = np.clip(np.ceil((hi - LO) / VOX).astype(int) + 1, 0, SHAPE)
    sl = tuple(slice(a, b) for a, b in zip(i0, i1))
    ax = [(LO[n] + np.arange(i0[n], i1[n]) * VOX).astype(np.float32) for n in range(3)]
    return sl, ax[0][:, None, None], ax[1][None, :, None], ax[2][None, None, :]
def apply(lo, hi, fn, k, cut=False):
    m = BAND + .01
    sl, x, y, z = region(np.asarray(lo) - m, np.asarray(hi) + m)
    d = fn(x, y, z)
    F[sl] = -smin(-F[sl], d, k) if cut else smin(F[sl], d, k)
def cone_d(x, y, z, p, q, r1, r2):
    a = q - p; L = max(a @ a, 1e-9)
    t = np.clip(((x-p[0])*a[0] + (y-p[1])*a[1] + (z-p[2])*a[2]) / L, 0, 1)
    return np.sqrt((x-p[0]-t*a[0])**2 + (y-p[1]-t*a[1])**2 + (z-p[2]-t*a[2])**2) - (r1 + (r2-r1)*t)
def cone(p, q, r1, r2, k=.02, cut=False):
    r = max(r1, r2)
    apply(np.minimum(p, q)-r, np.maximum(p, q)+r, lambda x, y, z: cone_d(x, y, z, p, q, r1, r2), k, cut)
def tube(pts, radii, k=.02):
    pts = np.asarray(pts); radii = np.broadcast_to(radii, len(pts)); m = BAND + .01; R = max(radii)
    sl, x, y, z = region(pts.min(0)-R-m, pts.max(0)+R+m); D = np.full(F[sl].shape, m, np.float32)
    for a, b, r, s in zip(pts[:-1], pts[1:], radii[:-1], radii[1:]):
        s2, x, y, z = region(np.minimum(a, b)-R-m, np.maximum(a, b)+R+m)
        loc = tuple(slice(q.start-o.start, q.stop-o.start) for q, o in zip(s2, sl))
        D[loc] = np.minimum(D[loc], cone_d(x, y, z, a, b, r, s))
    F[sl] = smin(F[sl], D, k)
def spline(pts, n=6):
    P = np.vstack([2*pts[0]-pts[1], pts, 2*pts[-1]-pts[-2]]); out = []
    for i in range(1, len(P)-2):
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(.5*(2*P[i] + (P[i+1]-P[i-1])*t + (2*P[i-1]-5*P[i]+4*P[i+1]-P[i+2])*t*t + (3*P[i]-P[i-1]-3*P[i+1]+P[i+2])*t**3))
    return np.array(out + [P[-2]])
def stube(pts, radii, k=.02):                             # smooth curve through the points
    q = spline(np.column_stack([np.array(pts), radii])); tube(q[:, :3], np.maximum(q[:, 3], .003), k)
def ball(p, r, k=.02): cone(p, p + V(0, 0, 1e-4), r, r, k)
def ell_d(x, y, z, c, r):
    k0 = np.sqrt(((x-c[0])/r[0])**2 + ((y-c[1])/r[1])**2 + ((z-c[2])/r[2])**2)
    k1 = np.sqrt(((x-c[0])/r[0]**2)**2 + ((y-c[1])/r[1]**2)**2 + ((z-c[2])/r[2]**2)**2)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
def ell(c, r, k=.04, cut=False): apply(c-r, c+r, lambda x, y, z: ell_d(x, y, z, c, r), k, cut)
def ring(c, n, R, r, k):
    def fn(x, y, z):
        h = (x-c[0])*n[0] + (y-c[1])*n[1] + (z-c[2])*n[2]
        d2 = (x-c[0])**2 + (y-c[1])**2 + (z-c[2])**2
        return np.sqrt((np.sqrt(np.maximum(d2 - h*h, 0)) - R)**2 + h*h) - r
    apply(c-R-r, c+R+r, fn, k)
def plate(a, b, c, thick, k):
    """A flat rounded triangle, for bones that lie under the skin."""
    ab, bc, ca = b-a, c-b, a-c; nor = np.cross(ab, ca)
    def fn(x, y, z):
        P = lambda o: (x-o[0], y-o[1], z-o[2]); dt = lambda p, v: p[0]*v[0] + p[1]*v[1] + p[2]*v[2]
        pa, pb, pc = P(a), P(b), P(c)
        def seg(p, e): t = np.clip(dt(p, e)/(e @ e), 0, 1); return sum((p[i]-t*e[i])**2 for i in range(3))
        out = np.sign(dt(pa, np.cross(ab, nor))) + np.sign(dt(pb, np.cross(bc, nor))) + np.sign(dt(pc, np.cross(ca, nor)))
        edge = np.minimum(np.minimum(seg(pa, ab), seg(pb, bc)), seg(pc, ca))
        return (np.sqrt(np.where(np.abs(out) > 2.5, dt(pa, nor)**2/(nor @ nor), edge)) - thick).astype(np.float32)
    apply(np.minimum(np.minimum(a, b), c)-thick, np.maximum(np.maximum(a, b), c)+thick, fn, k)
step = lambda a, b, v: (lambda t: t*t*(3-2*t))(np.clip((v-a)/(b-a), 0, 1))
Z0 = V(0, 0, 0)

def limb(a, b, stations, k=.03, seed=0., ridge=1.):
    """One continuous limb. stations: (position 0-1, radius, offset). Long muscle bundles and tendons run down it."""
    tt = np.linspace(0, 1, 201); st = [q[0] for q in stations]; ker = np.hanning(41); ker /= ker.sum()
    sm = lambda v: np.convolve(np.pad(np.interp(tt, st, v), 20, 'edge'), ker, 'valid')
    Rt = sm([q[1] for q in stations]); O = [sm([q[2][n] for q in stations]) for n in range(3)]
    ax = b-a; L2 = ax @ ax; d = unit(ax); u = unit(np.cross(d, V(0,1,0))); w = np.cross(d, u); Rm = Rt.max()*1.2 + .03
    def fn(x, y, z):
        t = np.clip(((x-a[0])*ax[0] + (y-a[1])*ax[1] + (z-a[2])*ax[2])/L2, 0, 1)
        q = [p - a[n] - t*ax[n] - np.interp(t, tt, O[n]) for n, p in enumerate((x, y, z))]
        ph = np.arctan2(sum(q[n]*w[n] for n in range(3)), sum(q[n]*u[n] for n in range(3)))
        win = .25 + .75*np.sqrt(np.maximum(np.sin(math.pi*t), 0))
        m = .17*(np.abs(np.cos(3*ph + 1.1*np.sin(3.2*t+seed) + seed)) - .62) + .085*(np.abs(np.cos(7*ph - 1.6*np.sin(4.1*t+seed) + 2*seed)) - .62)
        return ((np.sqrt(q[0]**2+q[1]**2+q[2]**2) - np.interp(t, tt, Rt)*(1 + ridge*win*m))*.9).astype(np.float32)
    apply(np.minimum(a, b)-Rm, np.maximum(a, b)+Rm, fn, k)

# ================= the body =================
# ---------- pelvis, belly, rib cage ----------
CH, CR = V(0, .025, 1.975), V(.150, .112, .205)          # rib cage, narrow and deep
ell(CH, CR, .05)
ell(V(0, .035, 1.555), V(.125, .085, .085), .05)          # pelvis
tube([V(0,.045,1.62), V(0,.050,1.70), V(0,.040,1.80)], [.074,.066,.078], .05)   # waist: barely there
ell(V(0, .010, 1.66), V(.075, .045, .055), .05)          # a little slack belly under the ribs
ell(V(0, .025, 1.475), V(.070, .060, .050), .05)          # crotch, smooth and sexless
for s in (1, -1):
    stube([V(s*.035,.085,1.62), V(s*.105,.040,1.62), V(s*.125,-.025,1.575), V(s*.070,-.050,1.50)], [.012,.014,.013,.010], .03)    # iliac crest
    for i in range(9):                                    # ribs, back to sternum
        z0 = 2.140 - i*.042; pts = []
        for a in np.linspace(0, 1, 14):
            th = math.radians(86 - 166*a); z = z0 - .105*math.sin(a*math.pi*.62) + .022*a
            w = math.sqrt(max(.12, 1 - ((z-CH[2])/CR[2])**2))
            if i > 6 and a > .74 - .14*(i-7): break      # floating ribs stop short
            pts.append(V(s*CR[0]*w*math.cos(th), CH[1] + CR[1]*w*math.sin(th), z))
        tube(pts, .0078, .013)
    cone(V(s*.018,-.080,2.152), V(s*.198,-.028,2.178), .008, .010, .035)      # clavicle
    plate(V(s*.180,.075,2.140), V(s*.055,.122,2.155), V(s*.080,.135,1.945), .0110, .030)   # shoulder blade, sharp
    stube([V(s*.026,.045,2.280), V(s*.075,.062,2.230), V(s*.145,.055,2.192), V(s*.208,.030,2.172)], [.030,.029,.027,.025], .045)   # trapezius, sloping off the neck
    ell(V(s*.232,.012,2.130), V(.040,.048,.075), .04)                                                                              # wasted deltoid
    ell(V(s*.105,-.025,2.105), V(.095,.060,.060), .05)                                                                             # flat pectoral under the collarbone
    stube([V(s*.060,.132,2.110), V(s*.120,.115,2.140), V(s*.175,.075,2.170), V(s*.215,.035,2.178)], [.005,.008,.010,.012], .02)    # blade ridge
cone(V(0,-.078,2.120), V(0,-.080,1.890), .011, .007, .03)                  # sternum
def spine_at(z): return float(np.interp(z, [1.50,1.65,1.80,1.98,2.12,2.20], [.110,.090,.105,.140,.120,.090]))
for z in np.arange(1.50, 2.24, .036):                      # every knob of the spine shows
    y = spine_at(z); cone(V(0,y-.012,z), V(0,y+.018,z-.008), .017, .009, .012)

# ---------- neck: thin, long, carried forward ----------
stube([V(0,.030,2.10), V(0,.020,2.20), V(0,-.025,2.29), V(0,-.075,2.37)], [.060,.052,.048,.054], .05)
for s in (1, -1):
    stube([V(s*.030,-.058,2.140), V(s*.036,-.052,2.220), V(s*.046,-.084,2.300), V(s*.056,-.118,2.372)], [.011,.012,.012,.012], .025)  # tendons to the jaw
for i in range(5): ring(V(0, -.012-.018*i, 2.215+.035*i), unit(V(0,.45,1)), .044, .0040, .010)     # windpipe rings under the skin

# ---------- arms: they hang to the shins ----------
J, NAILS = {}, []
for s in (1, -1):
    sh, el, wr = V(s*.222,.020,2.160), V(s*.300,.060,1.475), V(s*.372,-.010,.790)
    J[s] = dict(sh=sh, el=el, wr=wr)
    ball(sh, .040, .035)
    limb(sh, el, [(0,.037,Z0),(.25,.034,Z0),(.6,.027,Z0),(.88,.022,Z0),(1,.024,Z0)], .03, s*.7, .8)
    ball(el, .026, .025); cone(el, el+V(s*.003,.030,.004), .019, .010, .02)        # the point of the elbow
    limb(el, wr, [(0,.024,Z0),(.18,.029,Z0),(.40,.026,Z0),(.70,.018,Z0),(.92,.0155,Z0),(1,.017,Z0)], .025, 1+s*.5, .8)
    ball(wr+V(s*.008,.004,.004), .016, .02)
    d = unit(wr - el); u = unit(np.cross(V(0,1,0), d)); u = u if u[0]*s > 0 else -u
    f = np.cross(d, u); f = f if f[1] < 0 else -f          # f points forward
    stube([wr, wr+d*.05, wr+d*.10, wr+d*.135], [.018,.024,.027,.026], .022)          # long thin palm
    J[s]['palm'] = wr + d*.13; J[s]['fingers'] = []
    for n, (off, ang, L) in enumerate([(-.030,-.13,.94), (-.010,-.03,1.06), (.010,.05,1.02), (.029,.15,.86), (-.022,-.22,.60)]):
        thumb = n == 4
        b0 = wr + d*(.13 if not thumb else .078) + u*off + f*(.004 if not thumb else .016)
        dr = unit(d*math.cos(ang) + u*math.sin(ang) + f*(.35 if thumb else 0)); pts = [b0]
        for seg, bend in ((.125,.02), (.104,.16), (.085,.30)):
            pts.append(pts[-1] + unit(dr + f*(bend-.04)) * seg * L)
        tube([wr + d*.025 + u*off*.4, b0], [.0090,.0105], .010)                       # tendon over the back of the hand
        stube([pts[0], (pts[0]+pts[1])/2, pts[1], (pts[1]+pts[2])/2, pts[2], (pts[2]+pts[3])/2, pts[3]], [.0125,.0090,.0118,.0082,.0100,.0074,.0060], .008)
        J[s]['fingers'].append(pts)
        NAILS.append((pts[-1] - (pts[-1]-pts[-2])*.20, unit(pts[-1]-pts[-2]), f, .040*L**.5, .0062))

# ---------- legs: long, the knees never quite straight ----------
    hp, kn, an, bl = V(s*.100,.020,1.520), V(s*.132,-.060,.870), V(s*.150,.070,.170), V(s*.180,-.105,.052)
    J[s].update(hp=hp, kn=kn, an=an, bl=bl, toes=[])
    ball(hp, .050, .045)
    limb(hp, kn, [(0,.056,Z0),(.25,.052,V(s*.008,0,0)),(.58,.041,V(s*.004,.004,0)),(.86,.032,Z0),(1,.034,Z0)], .04, s*.4, .9)
    stube([V(s*.050,.090,1.600), V(s*.080,.100,1.540), V(s*.100,.080,1.470), V(s*.112,.040,1.400)], [.022,.036,.034,.022], .025)    # lean buttock
    ball(kn+V(0,-.010,.004), .021, .04); cone(kn+V(0,-.026,.016), kn+V(0,-.024,-.024), .017, .012, .024)   # knee cap
    limb(kn, an, [(0,.035,Z0),(.15,.036,V(0,.016,0)),(.32,.037,V(0,.024,0)),(.55,.027,V(0,.010,0)),(.82,.019,Z0),(1,.021,Z0)], .03, 2+s*.4, .9)
    ball(an+V(s*.012,0,.004), .020, .02); ball(an-V(s*.012,0,-.008), .018, .02)    # ankle bones
    heel = an + V(0,.030,-.128)
    cone(an, an+V(0,.004,-.070), .022, .028, .03)                                                   # ankle down into the foot
    stube([heel, an+V(0,-.020,-.098), (an+bl)/2 + V(0,0,-.040), bl + V(0,.010,.002)], [.030,.030,.026,.024], .035)   # heel, arch, ball
    # the foot: long, high arched, four long toes splayed out on the floor
    for n, (ang, L) in enumerate(((-.42,.84), (-.14,1.0), (.14,1.0), (.40,.86))):
        ang = s*(.10 + ang)
        dr = V(math.sin(ang), -math.cos(ang), 0)
        base = bl + V(math.sin(ang)*.020, 0, 0)
        pts = [base + V(0,0,.002), base + dr*.050*L + V(0,0,.010), base + dr*.100*L + V(0,0,.004), base + dr*.150*L + V(0,0,-.014), base + dr*.195*L + V(0,0,-.030)]
        stube(pts, [.0150,.0118,.0108,.0094,.0074], .010)
        stube([an + V(0,-.012,-.040) + dr*.006, (an+base)/2 + dr*.014 + V(0,0,-.006), base + V(0,0,.016)], [.0050,.0060,.0062], .010)   # tendon over the arch
        J[s]['toes'].append([pts[0], pts[-1]])
        NAILS.append((pts[-1] - (pts[-1]-pts[-2])*.25, unit(pts[-1]-pts[-2] + V(0,0,-.10)), V(0,0,-1), .034*L**.5, .0078))
    for ang in (-.28, 0., .28):                            # webbing between toes
        a2 = s*(.10 + ang); dr = V(math.sin(a2), -math.cos(a2), 0)
        stube([bl+V(0,0,.020)+dr*.005, bl+V(0,0,.006)+dr*.045, bl+V(0,0,-.006)+dr*.075], [.016,.012,.007], .02)
log("body")

# ---------- head: eyeless, long, with a gape from nose to chin ----------
HC, HR = V(0,-.165,2.445), V(.098,.118,.140)            # face and brow
OC, OR = V(0,-.068,2.510), V(.112,.122,.120)            # back of the skull
JC, JR = V(0,-.212,2.295), V(.066,.078,.110)            # long, narrow lower face
def head_d(x, y, z): return smin(smin(ell_d(x,y,z,HC,HR), ell_d(x,y,z,OC,OR), .06), ell_d(x,y,z,JC,JR), .055)
apply(np.minimum(np.minimum(HC-HR, JC-JR), OC-OR), np.maximum(np.maximum(HC+HR, JC+JR), OC+OR), head_d, .04)
def front(x, z):
    """Where the face is, looking straight at it from the front."""
    lo, hi = -.45, -.02
    for _ in range(26):
        m = (lo+hi)/2
        if head_d(np.float64(x), np.float64(m), np.float64(z)) < 0: hi = m
        else: lo = m
    return V(x, hi, z)
def on_head(q):
    c = V(0,-.13,2.42); d = unit(q-c); lo, hi = 0., .5
    for _ in range(24):
        m = (lo+hi)/2; w = c+d*m
        if head_d(*w) < 0: lo = m
        else: hi = m
    return c+d*lo
MC, MR = V(0,-.300,2.335), V(.037,.140,.098)          # the mouth: a tall slot, deep
for s in (1, -1):
    ell(V(s*.050,-.300,2.488), V(.034,.034,.024), .028, cut=True)                      # skin grown over where eyes would be
    ell(V(s*.074,-.236,2.418), V(.030,.034,.018), .03)                                 # cheekbones under it
    ell(V(s*.102,-.150,2.505), V(.036,.050,.040), .04, cut=True)                      # sunken temples
    stube([on_head(V(s*.085,-.20,2.40)), on_head(V(s*.075,-.21,2.31)), on_head(V(s*.050,-.24,2.22))], [.008,.010,.008], .02)  # jaw line
stube([front(-.080,2.520)+V(0,.020,0), front(-.040,2.528)+V(0,.004,0), front(0,2.532), front(.040,2.528)+V(0,.004,0), front(.080,2.520)+V(0,.020,0)], [.006,.010,.011,.010,.006], .025)   # brow
stube([front(0,2.505), front(0,2.470), front(0,2.445)], [.006,.008,.006], .018)    # a ridge where a nose should be
for s in (1, -1): ell(V(s*.010,-.296,2.452), V(.004,.012,.010), .006, cut=True)    # two slits for breathing
ell(MC, MR, .010, cut=True)
rim = []                                                 # lips: thin, pulled back
for a in np.linspace(0, 2*math.pi, 61):
    x, z = MC[0] + MR[0]*1.06*math.cos(a), MC[2] + MR[2]*1.03*math.sin(a)
    rim.append(front(x, z) + V(0, .006, 0))
tube(rim, .0072, .010)
for dz in (.026, -.030):                                 # creases round the gape
    pts = [front(MC[0] + (MR[0]+.020)*math.cos(a), MC[2] + (MR[2]+dz*.3)*math.sin(a)) + V(0,.002,0) for a in np.linspace(.25, math.pi-.25, 21)*(1 if dz > 0 else -1)]
    tube(pts, .0045, .012)
# the back of the skull and where it meets the neck
stube([on_head(V(0,-.25,2.60)), on_head(V(0,-.12,2.63)), on_head(V(0,.00,2.60)), on_head(V(0,.06,2.50))], [.003,.005,.006,.004], .025)   # crest
for s in (1, -1):
    stube([on_head(V(s*.07,-.18,2.58)), on_head(V(s*.09,-.06,2.59)), on_head(V(s*.08,.03,2.52))], [.005,.007,.005], .02)
    for n in range(3):
        stube([on_head(V(s*.005,.06,2.430-.024*n)), on_head(V(s*.06,.03,2.420-.024*n)), on_head(V(s*.10,-.04,2.425-.024*n))], [.0055,.005,.003], .012)
log("head")

# ---------- skin relief ----------
idx = np.nonzero(np.abs(F) < .016)
x, y, z = (LO[n] + idx[n]*VOX for n in range(3))
warp = .6*np.sin(11*z+3*x) + .5*np.sin(23*y-7*z)
rel = np.where(z > 1.2, 1., .45)*(.0005*np.sin(62*x+4*warp+9*z)*np.sin(57*y-3*warp+14*z) + .0004*np.sin(131*x+21*z+5*warp)*np.sin(117*z-80*y+4*warp))
F[idx] += rel.astype(np.float32)
g = vdb.FloatGrid(BAND); g.copyFromArray(F); g.transform = vdb.createLinearTransform(VOX)
pts, tris, quads = g.convertToPolygons(isovalue=0., adaptivity=0.)
pts = pts.astype(float) + LO
if len(tris): quads = np.vstack([quads, np.column_stack([tris, tris[:, 2]])])
lab = np.arange(len(pts))                                 # drop loose specks
while True:
    m = lab[quads].min(1); new = lab.copy()
    for c in range(4): np.minimum.at(new, quads[:, c], m)
    new = new[new]
    if (new == lab).all(): break
    lab = new
ids, cnt = np.unique(lab, return_counts=True); keep = lab == ids[cnt.argmax()]
log("sculpt:", len(pts), "points;", len(ids)-1, "loose pieces dropped, largest", sorted(cnt)[-3:])
quads = quads[keep[quads[:, 0]]]; remap = np.cumsum(keep)-1; quads = remap[quads]; pts = pts[keep]
a, b, c = pts[quads[:, 0]], pts[quads[:, 1]], pts[quads[:, 2]]
if np.einsum('ij,ij->i', a, np.cross(b, c)).sum() < 0: quads = quads[:, ::-1]

# ---------- Blender mesh ----------
bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene
def obj_from(name, v, f):
    me = bpy.data.meshes.new(name); me.from_pydata(np.asarray(v).tolist(), [], [list(dict.fromkeys(q)) for q in np.asarray(f).tolist()]); me.validate()
    o = bpy.data.objects.new(name, me); scn.collection.objects.link(o); return o
def activate(o):
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
high = obj_from("Sculpt", pts, quads); activate(high); bpy.ops.object.shade_smooth()
body = high.copy(); body.data = high.data.copy(); body.name = body.data.name = "Hollow"; scn.collection.objects.link(body); activate(body)
md = body.modifiers.new("d", 'DECIMATE'); md.ratio = SKIN_TRIS / (2*len(quads)); md.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier="d"); bpy.ops.object.shade_smooth()
log("game mesh:", len(body.data.polygons), "triangles")

SIDES = 7
def spike(base, d, bend, L, r, sides=SIDES, rings=5):
    d = unit(d); u = unit(np.cross(d, bend if abs(unit(bend) @ d) < .95 else V(1,0,.1))); w = np.cross(d, u); v = []
    for i in range(rings):
        t = i/rings; c = base + d*L*t + bend*L*.22*t*t; q = r*(1-t)**.75
        v += [c + (u*math.cos(a)+w*math.sin(a))*q for a in np.linspace(0, 2*math.pi, sides, endpoint=False)]
    v.append(base + d*L + bend*L*.22); f = []
    for i in range(rings-1):
        for j in range(sides): k = (j+1) % sides; f.append([i*sides+j, i*sides+k, (i+1)*sides+k, (i+1)*sides+j])
    f += [[(rings-1)*sides+j, (rings-1)*sides+(j+1) % sides, rings*sides] for j in range(sides)]
    return v, f
PER = SIDES*5 + 1
def spikes(name, items):
    v, f = [], []
    for it in items:
        a, b = spike(*it); f += [[i+len(v) for i in q] for q in b]; v += a
    me = bpy.data.meshes.new(name); me.from_pydata([list(p) for p in v], [], f)
    o = bpy.data.objects.new(name, me); scn.collection.objects.link(o); activate(o)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
    bpy.ops.object.shade_smooth(); return o
def teeth(upper):
    """Two rows of thin needles set back inside the gape, leaning in to the middle."""
    out = []
    for row, (inset, back, n) in enumerate(((.86, .014, 15), (.62, .052, 11))):
        for a in np.linspace(0, math.pi, n) + rng.uniform(-.06, .06, n):
            a = a if upper else -a
            x, z = MC[0] + MR[0]*inset*math.cos(a), MC[2] + MR[2]*(inset+.08)*math.sin(a)
            if abs(math.sin(a)) < .18: continue           # none in the corners
            p = front(x, z) + V(0, back, 0)
            to = unit(V(MC[0]-x, .15, MC[2]-z)); L = rng.uniform(.028, .052)*(1-.35*row)
            out.append((p - to*.006, to + rng.normal(0, .12, 3), V(0, 1, 0)*.4, L, rng.uniform(.0028, .0042)))
    return out
t_up, t_lo = spikes("TeethUpper", teeth(True)), spikes("TeethLower", teeth(False))
nails = spikes("Nails", NAILS)

# ---------- colour (vertex colours, so it survives export) ----------
def paint(o, col):
    at = o.data.color_attributes.new("Col", 'FLOAT_COLOR', 'POINT'); c = np.ones((len(o.data.vertices), 4), np.float32); c[:, :3] = col; at.data.foreach_set("color", c.ravel())
def arr(o, what): a = np.empty(len(o.data.vertices)*3, np.float32); o.data.vertices.foreach_get(what, a); return a.reshape(-1, 3).astype(float)
P, N = arr(high, "co"), arr(high, "normal")
def sample(q): i = np.clip(np.rint((q-LO)/VOX).astype(int), 0, np.array(SHAPE)-1); return F[i[:, 0], i[:, 1], i[:, 2]]
ao = np.clip(.5*sample(P+N*.010)/.010 + .5*sample(P+N*.030)/.030, 0, 1)
x, y, z = P.T
mott = .5 + .25*np.sin(13*x+5*np.sin(7*z))*np.sin(11*y+5*z) + .25*np.sin(23*z+17*x+3*np.sin(9*y))*np.sin(29*y-13*x)
val = .15 + .57*ao**1.4; val *= .84 + .24*mott; val *= .62 + .38*step(.0, 1.2, z)
SKIN = V(1.0, .93, .80)                                   # cold ivory, a little jaundiced
col = np.outer(val, SKIN)
col *= (1 - .10*np.clip(1 - ao, 0, 1)**2)[:, None] * V(1, .92, .86)        # creases go yellow-grey
dirty = step(.35, .0, z)                                  # feet and fingertips: grime
col *= (1 - .35*dirty)[:, None]
inside = step(.010, .001, ell_d(x, y, z, MC, MR)) * step(-.330, -.285, y)   # walls of the gape
deep = step(-.285, -.210, y)
inner = (V(.055, .018, .016)*(1-deep[:, None]) + V(.006, .003, .003)*deep[:, None])
col = col*(1-inside[:, None]) + inner*inside[:, None]
paint(high, col)
def shade(o, root, tip):
    n = len(o.data.vertices); k = np.minimum((np.arange(n) % PER)//SIDES, 5)/5
    paint(o, np.outer(1-k, root) + np.outer(k, tip))
for o in (t_up, t_lo): shade(o, V(.25,.20,.16), V(.70,.66,.56))
shade(nails, V(.32,.27,.20), V(.07,.06,.05))
def material(name, rough, spec):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; p = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    c = nt.nodes.new('ShaderNodeVertexColor'); c.layer_name = "Col"; nt.links.new(c.outputs['Color'], p.inputs['Base Color'])
    p.inputs['Roughness'].default_value = rough; p.inputs['Specular IOR Level'].default_value = spec; return m
skin, bone, horn = material("Skin", .55, .40), material("Teeth", .25, .55), material("Nail", .40, .45)
for o, m in ((t_up, bone), (t_lo, bone), (nails, horn)): o.data.materials.append(m)

# ---------- skeleton (the grinning monster's names, plus finger4 and toe4) ----------
B = [("root", None, V(0,0,0), V(0,0,.2)), ("hips", "root", V(0,.03,1.45), V(0,.04,1.70)), ("spine", "hips", V(0,.04,1.70), V(0,.04,1.90)),
     ("chest", "spine", V(0,.04,1.90), V(0,.03,2.16)), ("neck", "chest", V(0,.03,2.16), V(0,-.06,2.36)), ("head", "neck", V(0,-.06,2.36), V(0,-.14,2.62)),
     ("jaw", "head", V(0,-.150,2.400), V(0,-.290,2.215))]
FINGERS = ("finger1", "finger2", "finger3", "finger4", "thumb")
for s, e in ((1, ".L"), (-1, ".R")):
    j = J[s]
    B += [("shoulder"+e, "chest", V(s*.03,.01,2.16), j['sh']), ("upper_arm"+e, "shoulder"+e, j['sh'], j['el']), ("forearm"+e, "upper_arm"+e, j['el'], j['wr']), ("hand"+e, "forearm"+e, j['wr'], j['palm']),
          ("thigh"+e, "hips", j['hp'], j['kn']), ("shin"+e, "thigh"+e, j['kn'], j['an']), ("foot"+e, "shin"+e, j['an'], j['bl'])]
    for n, p in zip(FINGERS, j['fingers']):
        for i in range(3): B.append((f"{n}_{i+1}{e}", "hand"+e if i == 0 else f"{n}_{i}{e}", p[i], p[i+1]))
    for n, p in enumerate(j['toes'], 1): B.append((f"toe{n}{e}", "foot"+e, p[0], p[-1]))
ad = bpy.data.armatures.new("HollowRig"); rig = bpy.data.objects.new("HollowRig", ad); scn.collection.objects.link(rig); activate(rig)
bpy.ops.object.mode_set(mode='EDIT')
for n, par, h, t in B:
    b = ad.edit_bones.new(n); b.head, b.tail = h, t
    if par: b.parent = ad.edit_bones[par]
bpy.ops.object.mode_set(mode='OBJECT')
names = [b[0] for b in B]
def weights(P, rigid=None):
    if rigid: W = np.zeros((len(P), len(B))); W[:, names.index(rigid)] = 1; return W
    D = np.stack([np.full(len(P), 9.) if n in ("root", "jaw") else cone_d(P[:, 0], P[:, 1], P[:, 2], h, t, 0, 0) for n, _, h, t in B], 1)
    # the rib cage belongs to the chest: arms must not drag it when they lift
    ax_, pz = np.abs(P[:, 0]), P[:, 2]
    for i, (n, *_r) in enumerate(B):
        if n.startswith(("upper_arm", "forearm", "hand")): D[:, i] += .30*step(.205, .165, ax_)*step(2.150, 2.090, pz)*step(1.62, 1.72, pz)
        if n.startswith("shoulder"): D[:, i] += .30*step(2.120, 2.060, pz)*step(.225, .185, ax_)
        if n.startswith(("thigh",)): D[:, i] += .20*step(.075, .045, ax_)*step(1.50, 1.56, pz)
    x, y, z = P.T; inhead = step(2.31, 2.38, z + .40*np.clip(-y-.05, 0, .25))
    soft = np.where(z > 1.5, .022, .016); soft = np.where(((np.abs(x) > .30) & (z < 1.0)) | (z < .23), .0055, soft)
    W = np.exp(-(D - D.min(1, keepdims=True))/soft[:, None])
    h = names.index("head"); W /= W.sum(1, keepdims=True); W *= (1-inhead)[:, None]; W[:, h] += inhead
    jw = step(MC[2]+.012, MC[2]-.018, z) * step(-.135, -.185, y) * step(2.150, 2.205, z)
    W *= (1-jw)[:, None]; W[:, names.index("jaw")] += jw
    drop = np.argsort(W, 1)[:, :-4]; np.put_along_axis(W, drop, 0, 1); return W/W.sum(1, keepdims=True)
def skin_to(o, W):
    for i, n in enumerate(names):
        vg = o.vertex_groups.new(name=n)
        for v in np.nonzero(W[:, i] > .003)[0]: vg.add([int(v)], float(W[v, i]), 'REPLACE')
    o.parent = rig; o.modifiers.new("Armature", 'ARMATURE').object = rig
skin_to(body, weights(arr(body, 'co'))); skin_to(t_up, weights(arr(t_up, "co"), "head")); skin_to(t_lo, weights(arr(t_lo, "co"), "jaw"))
nw = np.zeros((len(nails.data.vertices), len(B)))
tips = [f"{n}_3{e}" for e in (".L", ".R") for n in FINGERS]
order = []
for s, e in ((1, ".L"), (-1, ".R")): order += [f"{n}_3{e}" for n in FINGERS] + [f"toe{k}{e}" for k in range(1, 5)]
for i, n in enumerate(order): nw[i*PER:(i+1)*PER, names.index(n)] = 1
skin_to(nails, nw); log("rigged:", len(B), "bones")

# ---------- skin textures, baked from the sculpt ----------
def flow(P):
    """Skin-grain coordinates: stretched along limbs (fibres), squeezed along toes, fingers and neck (cross wrinkles)."""
    W = weights(P); out = np.zeros_like(P)
    for i, (n, _, h, t) in enumerate(B):
        k = np.nonzero(W[:, i] > .001)[0]
        if not len(k): continue
        if n in ("head", "jaw", "hips", "spine", "chest", "root") or n.startswith("shoulder"): q = (P[k] - V(0,0,2))*(V(.42,.42,1.45) if n in ('head','jaw') else V(.50,.50,1.15))
        else:
            a = unit(t-h); u = unit(np.cross(a, V(0,1,.01))); w = np.cross(a, u); p = P[k]-h
            al = 1.7 if n[:3] in ("toe", "fin", "thu", "nec") else .22 if n[:4] in ("hand", "foot") else .16
            q = np.column_stack([p @ u, p @ w, (p @ a)*al])
        out[k] += q*W[k, i][:, None]
    return out
at = high.data.attributes.new("flow", 'FLOAT_VECTOR', 'POINT'); at.data.foreach_set("vector", flow(P).astype(np.float32).ravel())
nt = skin.node_tree; N_ = nt.nodes; L_ = nt.links.new; bs = next(n for n in N_ if n.type == 'BSDF_PRINCIPLED'); vc = next(n for n in N_ if n.type == 'VERTEX_COLOR')
def node(t, **k):
    n = N_.new(t)
    for a, v in k.items(): setattr(n, a, v)
    return n
def mth(op, a, b, clamp=False):
    n = node('ShaderNodeMath', operation=op, use_clamp=clamp)
    for i, v in enumerate((a, b)):
        if isinstance(v, (int, float)): n.inputs[i].default_value = v
        else: L_(v, n.inputs[i])
    return n.outputs[0]
fl_ = node('ShaderNodeAttribute', attribute_name="flow").outputs['Vector']
def noise(scale, detail, dist=0.):
    n = node('ShaderNodeTexNoise'); L_(fl_, n.inputs['Vector']); n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = detail; n.inputs['Distortion'].default_value = dist; return n.outputs[0]
def creases(scale, width):                                # thin dark lines between skin cells
    wob = node('ShaderNodeTexNoise'); L_(fl_, wob.inputs['Vector']); wob.inputs['Scale'].default_value = scale*.6; wob.inputs['Detail'].default_value = 3
    mix = node('ShaderNodeVectorMath', operation='MULTIPLY_ADD'); L_(wob.outputs['Color'], mix.inputs[0]); mix.inputs[1].default_value = (1.1/scale,)*3; L_(fl_, mix.inputs[2])
    v = node('ShaderNodeTexVoronoi', feature='DISTANCE_TO_EDGE'); L_(mix.outputs[0], v.inputs['Vector']); v.inputs['Scale'].default_value = scale
    return mth('MULTIPLY', v.outputs['Distance'], 1/width, True)   # 0 in the crease, 1 on the skin
fib, fine, blot = noise(80, 6, .5), noise(300, 4), noise(9, 4, .3)
c1, c2 = creases(55, .15), creases(150, .22)
hgt = mth('ADD', mth('ADD', mth('MULTIPLY', fib, 1.0), mth('MULTIPLY', c1, .14)), mth('ADD', mth('MULTIPLY', c2, .12), mth('MULTIPLY', fine, .25)))
bump = node('ShaderNodeBump'); bump.inputs['Strength'].default_value = .75; bump.inputs['Distance'].default_value = .0035; L_(hgt, bump.inputs['Height']); L_(bump.outputs[0], bs.inputs['Normal'])
# pale skin: thin dark creases, a waxy blotchiness, darker where the skin folds
tone = mth('MULTIPLY', mth('MULTIPLY', mth('ADD', .80, mth('MULTIPLY', c1, .20)), mth('ADD', .88, mth('MULTIPLY', c2, .12))), mth('ADD', .72, mth('MULTIPLY', mth('ADD', mth('MULTIPLY', fib, .35), mth('MULTIPLY', blot, .45)), 1.0)))
sc = node('ShaderNodeVectorMath', operation='SCALE'); L_(vc.outputs['Color'], sc.inputs[0]); L_(tone, sc.inputs['Scale'])
em = node('ShaderNodeEmission'); L_(sc.outputs[0], em.inputs['Color']); outn = next(n for n in N_ if n.type == 'OUTPUT_MATERIAL')
high.data.materials.clear(); high.data.materials.append(skin)
activate(body); body.data.materials.clear()
for c in list(body.data.color_attributes): body.data.color_attributes.remove(c)
def unwrap(angle):
    """Lays the skin out flat and returns the share of used texture that two faces both claim (they would bake over each other)."""
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=.0010)
    bpy.ops.uv.pack_islands(rotate=True, margin=.0012); bpy.ops.object.mode_set(mode='OBJECT')
    uv = np.empty(len(body.data.loops)*2, np.float32); body.data.uv_layers.active.data.foreach_get("uv", uv)
    tri = uv.reshape(-1, 3, 2).astype(float)*TEX; grid = np.zeros((TEX, TEX), np.uint8)
    for p in tri:
        lo = np.maximum(np.floor(p.min(0)).astype(int), 0); hi = np.minimum(np.ceil(p.max(0)).astype(int), TEX-1)
        gx = np.arange(lo[0], hi[0]+1)[:, None]+.5; gy = np.arange(lo[1], hi[1]+1)[None, :]+.5
        e = [(p[(i+1)%3][0]-p[i][0])*(gy-p[i][1])-(p[(i+1)%3][1]-p[i][1])*(gx-p[i][0]) for i in range(3)]
        grid[lo[0]:hi[0]+1, lo[1]:hi[1]+1] += ((e[0] > 1e-3) & (e[1] > 1e-3) & (e[2] > 1e-3)) | ((e[0] < -1e-3) & (e[1] < -1e-3) & (e[2] < -1e-3))
    share = (grid > 1).sum()/(grid > 0).sum(); log("unwrap at %d degrees: texture used %.0f%%, overlapping %.4f%%" % (angle, 100*(grid > 0).mean(), 100*share)); return share
assert all(len(p.vertices) == 3 for p in body.data.polygons)
tried = {}
for angle in (40, 32, 25, 18):
    tried[angle] = unwrap(angle)
    if tried[angle] < 3e-5: break
best = min(tried, key=tried.get)
if best != angle: unwrap(best)
log("layout kept:", best, "degrees")
final = bpy.data.materials.new("HollowSkin"); final.use_nodes = True; body.data.materials.append(final); fn_ = final.node_tree; fb = next(n for n in fn_.nodes if n.type == 'BSDF_PRINCIPLED')
fb.inputs['Roughness'].default_value = .48; fb.inputs['Specular IOR Level'].default_value = .45
fb.inputs['Subsurface Weight'].default_value = .08; fb.inputs['Subsurface Radius'].default_value = (.9, .45, .3)
scn.render.engine = 'CYCLES'; scn.cycles.samples = 1; scn.cycles.device = 'CPU'
bk = scn.render.bake; bk.use_selected_to_active = True; bk.cage_extrusion = .008; bk.max_ray_distance = .024; bk.margin = 8
bpy.ops.object.select_all(action='DESELECT'); high.select_set(True); body.select_set(True); bpy.context.view_layer.objects.active = body
scn.render.image_settings.file_format = 'JPEG'; scn.render.image_settings.quality = 93
for nm, kind in (("color", 'EMIT'), ("normal", 'NORMAL')):
    im = bpy.data.images.new("skin_"+nm, TEX, TEX, alpha=False, float_buffer=False)
    if kind == 'NORMAL': im.colorspace_settings.name = 'Non-Color'
    ti = fn_.nodes.new('ShaderNodeTexImage'); ti.image = im; fn_.nodes.active = ti
    L_((em if kind == 'EMIT' else bs).outputs[0], outn.inputs['Surface'])
    bpy.ops.object.bake(type=kind)
    im.filepath_raw = f"{OUT}/skin_{nm}.jpg"; im.file_format = 'JPEG'; im.save(quality=93)
    cs = im.colorspace_settings.name; im2 = bpy.data.images.load(f"{OUT}/skin_{nm}.jpg"); im2.colorspace_settings.name = cs; im2.pack(); ti.image = im2; bpy.data.images.remove(im)
    if kind == 'EMIT': fn_.links.new(ti.outputs[0], fb.inputs['Base Color'])
    else:
        nm_ = fn_.nodes.new('ShaderNodeNormalMap'); fn_.links.new(ti.outputs[0], nm_.inputs['Color']); fn_.links.new(nm_.outputs[0], fb.inputs['Normal'])
    log("baked", nm)
bpy.data.objects.remove(high)

# ---------- save and export ----------
meshes = [body, t_up, t_lo, nails]
log("total triangles:", sum(len(p.vertices)-2 for o in meshes for p in o.data.polygons))
bpy.ops.object.select_all(action='DESELECT')
for o in meshes+[rig]: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/hollow.glb", export_format='GLB', use_selection=True, export_tangents=True); log("glb")

# ---------- previews ----------
def light(loc, at, e, size, col=(1,1,1)):
    l = bpy.data.lights.new("L", 'AREA'); l.energy, l.size, l.color = e, size, col; o = bpy.data.objects.new("L", l); o.location = loc
    o.rotation_euler = (Vector(at)-Vector(loc)).to_track_quat('-Z', 'Y').to_euler(); scn.collection.objects.link(o); return o
w = bpy.data.worlds.new("W"); scn.world = w; w.use_nodes = True; next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND').inputs[0].default_value = (.010,.0105,.012,1)
light((-2.2,-3.2,3.6), (0,0,1.8), 120, .7); light((2.6,2.4,3.2), (0,0,1.6), 200, 1., (.8,.9,1)); light((-2.6,2.2,2.0), (0,0,1.4), 110, 1., (.8,.9,1)); light((2.8,-2.6,1.2), (0,0,1.4), 10, 2.)
fl = obj_from("Floor", [(-60,-60,0),(60,-60,0),(60,60,0),(-60,60,0)], [(0,1,2,3)]); fm = bpy.data.materials.new("Floor"); fm.use_nodes = True
q = next(n for n in fm.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); q.inputs['Base Color'].default_value = (.03,.03,.033,1); q.inputs['Roughness'].default_value = 1; q.inputs['Specular IOR Level'].default_value = 0; fl.data.materials.append(fm)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scn.collection.objects.link(cam); scn.camera = cam
r = scn.render; r.engine = 'BLENDER_EEVEE'; scn.eevee.taa_render_samples = 32; r.image_settings.file_format = 'PNG'; scn.view_settings.look = 'AgX - Medium High Contrast' if 'AgX' in scn.view_settings.view_transform else 'None'
ONLY = os.environ.get("HOLLOW_SHOTS", "")
def shot(name, az, at, dist, size, lens=70, h=0.):
    if ONLY and name not in ONLY.split(","): return
    a = math.radians(az); loc = Vector((math.sin(a)*dist, -math.cos(a)*dist, at[2]+h)); cam.location = loc + Vector((at[0], at[1], 0)); cam.data.lens = lens
    cam.rotation_euler = (Vector(at)-cam.location).to_track_quat('-Z', 'Y').to_euler(); r.resolution_x, r.resolution_y = size; r.filepath = f"{OUT}/preview-{name}.png"; bpy.ops.render.render(write_still=True); log(name)
for n, a in (("front",0), ("side",90), ("back",180)): shot(n, a, (0,0,1.32), 6.6, (700,1100))
shot('head-front', 0, (0,-.2,2.40), 1.3, (900,800)); shot('head-34', 38, (0,-.2,2.40), 1.3, (900,800)); shot('head-side', 90, (0,-.15,2.40), 1.4, (900,800))
shot('hand', 20, (.40,-.05,.65), 1.4, (900,900)); shot('feet', 24, (0,-.10,.10), 1.5, (1100,800), h=.35)
def rot(b, x=0, y=0, z=0):                                # rotate about world axes
    pb = rig.pose.bones[b]; m = pb.bone.matrix_local.to_3x3(); R = (Matrix.Rotation(math.radians(z),3,'Z') @ Matrix.Rotation(math.radians(y),3,'Y') @ Matrix.Rotation(math.radians(x),3,'X'))
    pb.rotation_mode = 'QUATERNION'; pb.rotation_quaternion = (m.inverted() @ R @ m).to_quaternion()
rot("jaw", x=22); bpy.context.view_layer.update(); shot("head-gape", 14, (0,-.2,2.36), 1.3, (900,800)); rot("jaw")
rot("spine", x=10); rot("chest", x=14, y=-3); rot("neck", x=12, y=6); rot("head", x=-4, y=10); rot("jaw", x=9)
rot("upper_arm.L", x=-22, y=6); rot("upper_arm.R", x=-14, y=-4); rot("forearm.L", x=-10); rot("forearm.R", x=-20)
rot("thigh.L", x=-12); rot("shin.L", x=16); rot("thigh.R", x=6); rot("shin.R", x=8)
bpy.context.view_layer.update(); shot("posed", -22, (0,-.05,1.30), 6.6, (860,1200))
for pb in rig.pose.bones: pb.rotation_quaternion = (1,0,0,0)
bpy.ops.wm.save_as_mainfile(filepath=f"{OUT}/hollow.blend"); log("done")
