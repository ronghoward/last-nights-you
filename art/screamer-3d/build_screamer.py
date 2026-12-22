"""Builds the Screamer: a gaunt, upright thing with a pale smeared face, two dragging black eye
sockets, a hole for a nose and a long mouth that never stops screaming. Lank black hair.
Sculpted mesh, hair, nails, rig, baked skin, previews, .blend and .glb.
Run: blender --background --factory-startup --python build_screamer.py -- <output folder>
Units are metres. Z is up and it faces -Y (+Z in Godot). Bone names match the grinning
monster's (art/monster-3d), plus finger4 and toe4, so the game's TallBody drives it."""
import bpy, sys, os, math, time
import numpy as np
import openvdb as vdb
from mathutils import Vector, Matrix

OUT = sys.argv[sys.argv.index("--") + 1]
os.makedirs(OUT, exist_ok=True)
T0 = time.time()
def log(*a): print(f"[{time.time()-T0:6.1f}s]", *a, flush=True)
rng = np.random.default_rng(1616)
V = lambda *a: np.array(a, dtype=float)
unit = lambda v: v / np.linalg.norm(v)

VOX, BAND, SKIN_TRIS, TEX = 0.0028, 0.05, 52000, 4096
if os.environ.get("SCREAMER_QUICK"): VOX, TEX = 0.004, 1024      # draft: coarser, faster
LO, HI = V(-.62, -.42, -.03), V(.62, .32, 2.80)
SHAPE = tuple(np.ceil((HI - LO) / VOX).astype(int))
F = np.full(SHAPE, BAND, np.float32)

# ---------- distance field helpers (as in build_hollow.py) ----------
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

# ================= the body: upright, starved, shoulders hunched up round the neck =================
CH, CR = V(0, .020, 1.985), V(.155, .108, .200)          # rib cage
ell(CH, CR, .05)
ell(V(0, .030, 1.560), V(.130, .085, .085), .05)          # pelvis
tube([V(0,.040,1.62), V(0,.045,1.70), V(0,.035,1.80)], [.078,.070,.082], .05)   # waist, pinched
ell(V(0, .000, 1.67), V(.080, .050, .060), .05)          # a hollow little belly
ell(V(0, .020, 1.480), V(.072, .060, .050), .05)          # crotch, smooth and sexless
for s in (1, -1):
    stube([V(s*.035,.080,1.62), V(s*.108,.035,1.62), V(s*.128,-.030,1.575), V(s*.072,-.055,1.50)], [.012,.014,.013,.010], .03)    # iliac crest
    for i in range(9):                                    # ribs, back to sternum
        z0 = 2.150 - i*.042; pts = []
        for a in np.linspace(0, 1, 14):
            th = math.radians(86 - 166*a); z = z0 - .100*math.sin(a*math.pi*.62) + .022*a
            w = math.sqrt(max(.12, 1 - ((z-CH[2])/CR[2])**2))
            if a > .80 or (i > 6 and a > .74 - .14*(i-7)): break      # they fade under the pectorals; floating ribs stop short
            pts.append(V(s*CR[0]*w*math.cos(th), CH[1] + CR[1]*w*math.sin(th), z))
        tube(pts, .0056, .018)
    cone(V(s*.018,-.082,2.175), V(s*.200,-.030,2.205), .009, .011, .035)      # clavicle, high: the shoulders are shrugged
    plate(V(s*.185,.070,2.160), V(s*.055,.118,2.170), V(s*.080,.130,1.960), .0110, .030)   # shoulder blade
    stube([V(s*.030,.040,2.330), V(s*.080,.055,2.275), V(s*.150,.048,2.225), V(s*.212,.025,2.200)], [.034,.033,.030,.027], .045)   # trapezius, bunched up to the ears
    ell(V(s*.235,.008,2.160), V(.042,.050,.075), .04)                                                                              # wasted deltoid
    ell(V(s*.105,-.030,2.120), V(.095,.058,.060), .05)                                                                             # flat pectoral
cone(V(0,-.080,2.140), V(0,-.082,1.900), .011, .007, .03)                  # sternum
def spine_at(z): return float(np.interp(z, [1.50,1.65,1.80,1.98,2.12,2.22], [.105,.085,.100,.135,.118,.085]))
for z in np.arange(1.50, 2.26, .036):                      # every knob of the spine shows
    y = spine_at(z); cone(V(0,y-.012,z), V(0,y+.018,z-.008), .017, .009, .012)

# ---------- neck: long and straight up ----------
stube([V(0,.025,2.12), V(0,.020,2.22), V(0,.005,2.31), V(0,-.020,2.38)], [.058,.050,.047,.052], .05)
for s in (1, -1):
    stube([V(s*.028,-.060,2.170), V(s*.034,-.052,2.250), V(s*.046,-.070,2.320), V(s*.060,-.090,2.380)], [.011,.012,.012,.011], .025)  # tendons up to the jaw

# ---------- arms: long, but a man's arms; they hang to the middle of the thigh ----------
J, NAILS = {}, []
for s in (1, -1):
    sh, el, wr = V(s*.230,.015,2.180), V(s*.272,.050,1.625), V(s*.300,-.020,1.095)
    J[s] = dict(sh=sh, el=el, wr=wr)
    ball(sh, .040, .035)
    limb(sh, el, [(0,.038,Z0),(.25,.035,Z0),(.6,.028,Z0),(.88,.023,Z0),(1,.025,Z0)], .03, s*.7, .8)
    ball(el, .027, .025); cone(el, el+V(s*.003,.030,.004), .019, .010, .02)        # the point of the elbow
    limb(el, wr, [(0,.025,Z0),(.18,.030,Z0),(.40,.027,Z0),(.70,.019,Z0),(.92,.016,Z0),(1,.018,Z0)], .025, 1+s*.5, .8)
    ball(wr+V(s*.008,.004,.004), .017, .02)
    d = unit(wr - el); u = unit(np.cross(V(0,1,0), d)); u = u if u[0]*s > 0 else -u
    f = np.cross(d, u); f = f if f[1] < 0 else -f          # f points forward
    stube([wr, wr+d*.04, wr+d*.075, wr+d*.10], [.019,.026,.029,.027], .022)           # bony palm
    J[s]['palm'] = wr + d*.10; J[s]['fingers'] = []
    for n, (off, ang, L) in enumerate([(-.031,-.12,.92), (-.010,-.03,1.05), (.010,.05,1.0), (.030,.14,.82), (-.024,-.24,.70)]):
        thumb = n == 4
        b0 = wr + d*(.10 if not thumb else .052) + u*off + f*(.004 if not thumb else .018)
        dr = unit(d*math.cos(ang) + u*math.sin(ang) + f*(.35 if thumb else 0)); pts = [b0]
        for seg, bend in ((.072,.06), (.054,.22), (.040,.32)):
            pts.append(pts[-1] + unit(dr + f*(bend-.04)) * seg * L)
        tube([wr + d*.020 + u*off*.4, b0], [.0090,.0105], .010)                       # tendon over the back of the hand
        stube([pts[0], (pts[0]+pts[1])/2, pts[1], (pts[1]+pts[2])/2, pts[2], (pts[2]+pts[3])/2, pts[3]], [.0125,.0092,.0115,.0084,.0098,.0076,.0062], .008)
        J[s]['fingers'].append(pts)
        NAILS.append((pts[-1] - (pts[-1]-pts[-2])*.25, unit(pts[-1]-pts[-2]), f, .028*L**.5, .0060))

# ---------- legs ----------
    hp, kn, an, bl = V(s*.102,.015,1.525), V(s*.122,-.050,.875), V(s*.135,.065,.170), V(s*.160,-.095,.050)
    J[s].update(hp=hp, kn=kn, an=an, bl=bl, toes=[])
    ball(hp, .052, .045)
    limb(hp, kn, [(0,.058,Z0),(.25,.054,V(s*.008,0,0)),(.58,.043,V(s*.004,.004,0)),(.86,.033,Z0),(1,.035,Z0)], .04, s*.4, .9)
    stube([V(s*.050,.085,1.600), V(s*.080,.095,1.540), V(s*.100,.075,1.470), V(s*.112,.035,1.400)], [.022,.036,.034,.022], .025)    # lean buttock
    ball(kn+V(0,-.010,.004), .022, .04); cone(kn+V(0,-.026,.016), kn+V(0,-.024,-.024), .017, .012, .024)   # knee cap
    limb(kn, an, [(0,.036,Z0),(.15,.037,V(0,.016,0)),(.32,.038,V(0,.024,0)),(.55,.028,V(0,.010,0)),(.82,.020,Z0),(1,.022,Z0)], .03, 2+s*.4, .9)
    ball(an+V(s*.012,0,.004), .020, .02); ball(an-V(s*.012,0,-.008), .018, .02)    # ankle bones
    heel = an + V(0,.028,-.128)
    cone(an, an+V(0,.004,-.070), .023, .029, .03)
    stube([heel, an+V(0,-.020,-.098), (an+bl)/2 + V(0,0,-.040), bl + V(0,.010,.002)], [.031,.031,.027,.025], .035)   # heel, arch, ball
    for n, (ang, L) in enumerate(((-.36,.80), (-.12,1.0), (.12,.96), (.34,.82))):    # four long toes, gripping
        ang = s*(.08 + ang)
        dr = V(math.sin(ang), -math.cos(ang), 0)
        base = bl + V(math.sin(ang)*.018, 0, 0)
        pts = [base + V(0,0,.002), base + dr*.040*L + V(0,0,.010), base + dr*.080*L + V(0,0,.004), base + dr*.118*L + V(0,0,-.012), base + dr*.150*L + V(0,0,-.028)]
        stube(pts, [.0150,.0120,.0110,.0096,.0076], .010)
        stube([an + V(0,-.012,-.040) + dr*.006, (an+base)/2 + dr*.014 + V(0,0,-.006), base + V(0,0,.016)], [.0050,.0060,.0062], .010)   # tendon over the arch
        J[s]['toes'].append([pts[0], pts[-1]])
        NAILS.append((pts[-1] - (pts[-1]-pts[-2])*.25, unit(pts[-1]-pts[-2] + V(0,0,-.10)), V(0,0,-1), .028*L**.5, .0072))
log("body")

# ---------- head: a long human skull, the jaw hanging open in a scream ----------
HC, HR = V(0,-.095,2.490), V(.088,.105,.125)            # face and brow
OC, OR = V(0,-.030,2.560), V(.100,.118,.118)            # the cranium
JC, JR = V(0,-.100,2.330), V(.072,.088,.118)            # lower face, dragged long by the open jaw
def head_d(x, y, z): return smin(smin(ell_d(x,y,z,HC,HR), ell_d(x,y,z,OC,OR), .06), ell_d(x,y,z,JC,JR), .05)
apply(np.minimum(np.minimum(HC-HR, JC-JR), OC-OR), np.maximum(np.maximum(HC+HR, JC+JR), OC+OR), head_d, .04)
def front(x, z):
    """Where the face is, looking straight at it from the front."""
    lo, hi = -.40, -.02
    for _ in range(26):
        m = (lo+hi)/2
        if head_d(np.float64(x), np.float64(m), np.float64(z)) < 0: hi = m
        else: lo = m
    return V(x, hi, z)
HEADC = V(0,-.06,2.47)
def on_head(q, c=HEADC):
    d = unit(q-c); lo, hi = 0., .5
    for _ in range(24):
        m = (lo+hi)/2; w = c+d*m
        if head_d(*w) < 0: lo = m
        else: hi = m
    return c+d*lo
EYES = [(V(s*.041,-.186,2.515), V(.029,.046,.035)) for s in (1, -1)]       # big sockets
DRAG = [(V(s*.039,-.178,2.482), V(.019,.040,.030)) for s in (1, -1)]       # and where they drag down the cheek
NOSE = (V(0,-.202,2.448), V(.013,.030,.021))
MC, MR = V(0,-.168,2.330), V(.038,.140,.076)            # the mouth: a long hole straight down the throat
for s in (1, -1):
    ell(V(s*.058,-.172,2.455), V(.022,.022,.010), .04)                                # cheekbones
    ell(V(s*.064,-.150,2.390), V(.026,.040,.034), .03, cut=True)                      # cheeks sucked in under them
    ell(V(s*.094,-.075,2.555), V(.030,.050,.040), .04, cut=True)                      # sunken temples
stube([front(-.074,2.552)+V(0,.016,0), front(-.036,2.560)+V(0,.003,0), front(0,2.562), front(.036,2.560)+V(0,.003,0), front(.074,2.552)+V(0,.016,0)], [.006,.010,.010,.010,.006], .025)   # brow
stube([front(0,2.540), front(0,2.505), front(0,2.478)], [.005,.007,.006], .018)    # bridge of the nose
for c, r in EYES + DRAG: ell(c, r, .020, cut=True)
ell(*NOSE, .010, cut=True)
ell(MC, MR, .012, cut=True)
rim = []                                                 # lips: thin, stretched round the scream
for a in np.linspace(0, 2*math.pi, 61):
    x, z = MC[0] + MR[0]*1.06*math.cos(a), MC[2] + MR[2]*1.03*math.sin(a)
    rim.append(front(x, z) + V(0, .005, 0))
tube(rim, .0060, .010)
cone(front(0,2.236)+V(0,.012,0), front(0,2.214)+V(0,.016,0), .010, .006, .02)        # point of the chin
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
body = high.copy(); body.data = high.data.copy(); body.name = body.data.name = "Screamer"; scn.collection.objects.link(body); activate(body)
md = body.modifiers.new("d", 'DECIMATE'); md.ratio = SKIN_TRIS / (2*len(quads)); md.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier="d"); bpy.ops.object.shade_smooth()
log("game mesh:", len(body.data.polygons), "triangles")

def spike(base, d, bend, L, r, sides=7, rings=5, flat=1.):
    d = unit(d); u = unit(np.cross(d, bend if abs(unit(bend) @ d) < .95 else V(1,0,.1))); w = np.cross(d, u); v = []
    for i in range(rings):
        t = i/rings; c = base + d*L*t + bend*L*.22*t*t; q = r*(1-t)**.75
        v += [c + (u*math.cos(a)*flat + w*math.sin(a))*q for a in np.linspace(0, 2*math.pi, sides, endpoint=False)]
    v.append(base + d*L + bend*L*.22); f = []
    for i in range(rings-1):
        for j in range(sides): k = (j+1) % sides; f.append([i*sides+j, i*sides+k, (i+1)*sides+k, (i+1)*sides+j])
    f += [[(rings-1)*sides+j, (rings-1)*sides+(j+1) % sides, rings*sides] for j in range(sides)]
    return v, f
def spikes(name, items, **kw):
    v, f = [], []
    for it in items:
        a, b = spike(*it, **kw); f += [[i+len(v) for i in q] for q in b]; v += a
    me = bpy.data.meshes.new(name); me.from_pydata([list(p) for p in v], [], f)
    o = bpy.data.objects.new(name, me); scn.collection.objects.link(o); activate(o)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
    bpy.ops.object.shade_smooth(); return o
nails = spikes("Nails", NAILS)
NAIL_PER = 7*5 + 1

# ---------- hair: lank black clumps that lie on the skull and hang; a ragged fringe ----------
def hairline(ang): return 2.585 - .225*(abs(ang)/math.pi)**.8     # front 2.585, over the ears 2.45, nape 2.36
DOWN = V(0, 0, -1)
def strand(p, L, r, wild, sweep=None):
    """A wet clump: it clings to the skull down from its root, then hangs. Points, radii and the way out."""
    q, seg, n0 = [p], .022, unit(p - HEADC); outs = [n0]
    d = (DOWN if sweep is None else sweep) - n0*(n0 @ (DOWN if sweep is None else sweep))
    d = unit(d) if np.linalg.norm(d) > .25 else unit(V(n0[0], n0[1], 0) + DOWN*.3)
    for i in range(1, max(3, int(L/seg)) + 1):
        c = q[-1] + d*seg; off = .005 + .0012*i
        if c[2] > 2.27:                                    # still on the head: lie on it
            sfc = on_head(c); out = unit(sfc - HEADC); c = sfc + out*off
        else: out = outs[-1]
        d = unit(d*.55 + (DOWN - out*(out @ DOWN))*.45 + out*.03 + rng.normal(0, wild, 3)) if c[2] > 2.27 else unit(d*.35 + DOWN*.65 + rng.normal(0, wild*.5, 3))
        q.append(c); outs.append(out)
        if c[2] < 2.22: break
    t = np.linspace(0, 1, len(q)); return np.array(q), r*(1 - t**1.6)*(.7 + .3*np.sin(math.pi*np.minimum(t*1.4, 1))), outs
SIDES_H = 4
HV, HF, HT, tries, NS = [], [], [], 0, 0
while NS < 330 and tries < 20000:
    tries += 1
    g = rng.normal(0, 1, 3); g[2] = abs(g[2])*1.5 - .40; g = unit(g)
    p = on_head(HEADC + g*.3); ang = math.atan2(p[0], -(p[1]-HEADC[1]))
    if p[2] < hairline(ang) + rng.uniform(-.010, .014): continue
    fringe = False                                         # no fringe: the brow stays bare, as in the picture
    L = rng.uniform(.03, .055) if fringe else rng.uniform(.20, .30) + .12*abs(ang)/math.pi
    sweep = None if fringe or abs(ang) > .9 else unit(V(math.copysign(.55, p[0] + 1e-6), .9, -.35))   # off the face: back and to the side
    pts, rad, outs = strand(p - unit(p-HEADC)*.004, L, rng.uniform(.006, .009) if fringe else rng.uniform(.011, .018), .10 if fringe else .05, sweep)
    base = len(HV)
    for i, (c, rr, out) in enumerate(zip(pts, rad, outs)):
        tg = unit(pts[min(i+1, len(pts)-1)] - pts[max(i-1, 0)]); w = unit(np.cross(tg, out)); u = np.cross(w, tg)
        for k in range(SIDES_H):
            a = 2*math.pi*k/SIDES_H; HV.append(c + (w*math.cos(a)*1.0 + u*math.sin(a)*.35)*max(rr, .0008)); HT.append(i/(len(pts)-1))
    for i in range(len(pts)-1):
        for k in range(SIDES_H):
            k2 = (k+1) % SIDES_H; HF.append([base+i*SIDES_H+k, base+i*SIDES_H+k2, base+(i+1)*SIDES_H+k2, base+(i+1)*SIDES_H+k])
    NS += 1
hair = obj_from("Hair", HV, HF); activate(hair)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT'); bpy.ops.object.shade_smooth()
log("hair:", NS, "clumps,", len(HF)*2, "triangles")

# ---------- colour (vertex colours, so it survives export) ----------
def paint(o, col):
    at = o.data.color_attributes.new("Col", 'FLOAT_COLOR', 'POINT'); c = np.ones((len(o.data.vertices), 4), np.float32); c[:, :3] = col; at.data.foreach_set("color", c.ravel())
def arr(o, what): a = np.empty(len(o.data.vertices)*3, np.float32); o.data.vertices.foreach_get(what, a); return a.reshape(-1, 3).astype(float)
P, N = arr(high, "co"), arr(high, "normal")
def sample(q): i = np.clip(np.rint((q-LO)/VOX).astype(int), 0, np.array(SHAPE)-1); return F[i[:, 0], i[:, 1], i[:, 2]]
ao = np.clip(.5*sample(P+N*.010)/.010 + .5*sample(P+N*.030)/.030, 0, 1)
x, y, z = P.T
def streaks(x, y, z, k=1.):
    """Thin vertical smears: fast across, slow down, like the face was dragged down wet paint."""
    s = np.zeros_like(x)
    for th, kk, ph in ((0.0, 260, .3), (1.1, 210, 2.1), (2.3, 330, 4.0), (.6, 170, 5.2), (1.8, 410, .9)):
        drift = 1.6*np.sin(3.1*z + ph) + .8*np.sin(7.3*z + 2*ph)
        s += np.sin(kk*k*(x*math.cos(th) + y*math.sin(th)) + drift + 3*np.sin(1.7*z*kk/100 + ph))
    return np.clip(.5 + s/3.2, 0, 1)
st = streaks(x, y, z)
val = .20 + .62*ao**1.3
val *= .50 + .50*st                                       # the smears
val *= .30 + .70*step(.25, 2.15, z)                       # it fades into the dark towards the floor
SKIN = V(1.0, .985, .95)                                  # chalk white, the face brightest
col = np.outer(val, SKIN)
face = step(2.22, 2.30, z) * step(-.02, -.10, y)
col *= (1 + .25*face)[:, None]
for c, r in EYES + DRAG + [NOSE]:                         # the holes are black
    col *= (1 - .97*step(.012, .001, ell_d(x, y, z, c, r)))[:, None]
mouth = step(.012, .001, ell_d(x, y, z, MC, MR))
col *= (1 - .99*mouth)[:, None]
for s in (1, -1):                                         # black running down from the eyes
    dx = np.abs(x - s*.040)
    run = step(.034, .012, dx) * step(2.49, 2.46, z) * step(2.30, 2.40, z) * step(-.10, -.15, y)
    col *= (1 - .75*run*step(.45, .80, streaks(x, y, z, 1.7)))[:, None]
ang = np.arctan2(x, -(y-HEADC[1])); scalp = step(-.012, .010, z - (2.585 - .225*(np.abs(ang)/math.pi)**.8)) * step(-.05, 0, -(np.abs(x) - .14)) * step(2.30, 2.34, z)
col = col*(1-scalp[:, None]) + V(.018, .016, .015)*scalp[:, None]
paint(high, col)
def shade(o, per, sides, rings, root, tip):
    n = len(o.data.vertices); k = np.minimum((np.arange(n) % per)//sides, rings)/rings
    paint(o, np.outer(1-k, root) + np.outer(k, tip))
shade(nails, NAIL_PER, 7, 5, V(.30,.27,.22), V(.05,.045,.04))
ht = np.array(HT)[:, None]; paint(hair, (1-ht)*V(.010,.009,.009) + ht*V(.040,.038,.036))
def material(name, rough, spec):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; p = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    c = nt.nodes.new('ShaderNodeVertexColor'); c.layer_name = "Col"; nt.links.new(c.outputs['Color'], p.inputs['Base Color'])
    p.inputs['Roughness'].default_value = rough; p.inputs['Specular IOR Level'].default_value = spec; return m
skin, horn, mane = material("Skin", .55, .40), material("Nail", .40, .45), material("Hair", .62, .30)
nails.data.materials.append(horn); hair.data.materials.append(mane)

# ---------- skeleton (the grinning monster's names, plus finger4 and toe4) ----------
B = [("root", None, V(0,0,0), V(0,0,.2)), ("hips", "root", V(0,.03,1.45), V(0,.04,1.70)), ("spine", "hips", V(0,.04,1.70), V(0,.04,1.90)),
     ("chest", "spine", V(0,.04,1.90), V(0,.03,2.18)), ("neck", "chest", V(0,.03,2.18), V(0,-.03,2.38)), ("head", "neck", V(0,-.03,2.38), V(0,-.06,2.66)),
     ("jaw", "head", V(0,-.060,2.440), V(0,-.170,2.215))]
FINGERS = ("finger1", "finger2", "finger3", "finger4", "thumb")
for s, e in ((1, ".L"), (-1, ".R")):
    j = J[s]
    B += [("shoulder"+e, "chest", V(s*.03,.01,2.18), j['sh']), ("upper_arm"+e, "shoulder"+e, j['sh'], j['el']), ("forearm"+e, "upper_arm"+e, j['el'], j['wr']), ("hand"+e, "forearm"+e, j['wr'], j['palm']),
          ("thigh"+e, "hips", j['hp'], j['kn']), ("shin"+e, "thigh"+e, j['kn'], j['an']), ("foot"+e, "shin"+e, j['an'], j['bl'])]
    for n, p in zip(FINGERS, j['fingers']):
        for i in range(3): B.append((f"{n}_{i+1}{e}", "hand"+e if i == 0 else f"{n}_{i}{e}", p[i], p[i+1]))
    for n, p in enumerate(j['toes'], 1): B.append((f"toe{n}{e}", "foot"+e, p[0], p[-1]))
ad = bpy.data.armatures.new("ScreamerRig"); rig = bpy.data.objects.new("ScreamerRig", ad); scn.collection.objects.link(rig); activate(rig)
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
        if n.startswith(("upper_arm", "forearm", "hand")): D[:, i] += .30*step(.205, .165, ax_)*step(2.170, 2.110, pz)*step(1.62, 1.72, pz)
        if n.startswith("shoulder"): D[:, i] += .30*step(2.140, 2.080, pz)*step(.225, .185, ax_)
        if n.startswith(("thigh",)): D[:, i] += .20*step(.075, .045, ax_)*step(1.50, 1.56, pz)
    x, y, z = P.T; inhead = step(2.30, 2.37, z + .45*np.clip(-y-.04, 0, .25))
    soft = np.where(z > 1.5, .022, .016); soft = np.where(((np.abs(x) > .26) & (z < 1.16) & (z > .6)) | (z < .23), .0055, soft)
    W = np.exp(-(D - D.min(1, keepdims=True))/soft[:, None])
    h = names.index("head"); W /= W.sum(1, keepdims=True); W *= (1-inhead)[:, None]; W[:, h] += inhead
    jw = step(MC[2]+.012, MC[2]-.018, z) * step(-.075, -.115, y) * step(2.140, 2.195, z)
    W *= (1-jw)[:, None]; W[:, names.index("jaw")] += jw
    drop = np.argsort(W, 1)[:, :-4]; np.put_along_axis(W, drop, 0, 1); return W/W.sum(1, keepdims=True)
def skin_to(o, W):
    for i, n in enumerate(names):
        vg = o.vertex_groups.new(name=n)
        for v in np.nonzero(W[:, i] > .003)[0]: vg.add([int(v)], float(W[v, i]), 'REPLACE')
    o.parent = rig; o.modifiers.new("Armature", 'ARMATURE').object = rig
skin_to(body, weights(arr(body, 'co'))); skin_to(hair, weights(arr(hair, "co"), "head"))
nw = np.zeros((len(nails.data.vertices), len(B)))
order = []
for s, e in ((1, ".L"), (-1, ".R")): order += [f"{n}_3{e}" for n in FINGERS] + [f"toe{k}{e}" for k in range(1, 5)]
for i, n in enumerate(order): nw[i*NAIL_PER:(i+1)*NAIL_PER, names.index(n)] = 1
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
hgt = mth('ADD', mth('ADD', mth('MULTIPLY', fib, 1.0), mth('MULTIPLY', c1, .10)), mth('ADD', mth('MULTIPLY', c2, .08), mth('MULTIPLY', fine, .25)))
bump = node('ShaderNodeBump'); bump.inputs['Strength'].default_value = .6; bump.inputs['Distance'].default_value = .003; L_(hgt, bump.inputs['Height']); L_(bump.outputs[0], bs.inputs['Normal'])
# chalky skin: faint creases, a waxy blotchiness
tone = mth('MULTIPLY', mth('MULTIPLY', mth('ADD', .86, mth('MULTIPLY', c1, .14)), mth('ADD', .92, mth('MULTIPLY', c2, .08))), mth('ADD', .78, mth('MULTIPLY', mth('ADD', mth('MULTIPLY', fib, .30), mth('MULTIPLY', blot, .40)), .8)))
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
final = bpy.data.materials.new("ScreamerSkin"); final.use_nodes = True; body.data.materials.append(final); fn_ = final.node_tree; fb = next(n for n in fn_.nodes if n.type == 'BSDF_PRINCIPLED')
fb.inputs['Roughness'].default_value = .62; fb.inputs['Specular IOR Level'].default_value = .35
fb.inputs['Subsurface Weight'].default_value = .05; fb.inputs['Subsurface Radius'].default_value = (.9, .6, .5)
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
meshes = [body, hair, nails]
log("total triangles:", sum(len(p.vertices)-2 for o in meshes for p in o.data.polygons))
bpy.ops.object.select_all(action='DESELECT')
for o in meshes+[rig]: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/screamer.glb", export_format='GLB', use_selection=True, export_tangents=True); log("glb")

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
ONLY = os.environ.get("SCREAMER_SHOTS", "")
def shot(name, az, at, dist, size, lens=70, h=0.):
    if ONLY and name not in ONLY.split(","): return
    a = math.radians(az); loc = Vector((math.sin(a)*dist, -math.cos(a)*dist, at[2]+h)); cam.location = loc + Vector((at[0], at[1], 0)); cam.data.lens = lens
    cam.rotation_euler = (Vector(at)-cam.location).to_track_quat('-Z', 'Y').to_euler(); r.resolution_x, r.resolution_y = size; r.filepath = f"{OUT}/preview-{name}.png"; bpy.ops.render.render(write_still=True); log(name)
for n, a in (("front",0), ("side",90), ("back",180)): shot(n, a, (0,0,1.38), 6.6, (700,1100))
shot('head-front', 0, (0,-.1,2.44), 1.2, (900,800)); shot('head-34', 38, (0,-.1,2.44), 1.2, (900,800)); shot('head-side', 90, (0,-.05,2.44), 1.3, (900,800))
shot('hand', 20, (.32,-.05,.98), 1.2, (900,900)); shot('feet', 24, (0,-.10,.10), 1.5, (1100,800), h=.35)
def rot(b, x=0, y=0, z=0):                                # rotate about world axes
    pb = rig.pose.bones[b]; m = pb.bone.matrix_local.to_3x3(); R = (Matrix.Rotation(math.radians(z),3,'Z') @ Matrix.Rotation(math.radians(y),3,'Y') @ Matrix.Rotation(math.radians(x),3,'X'))
    pb.rotation_mode = 'QUATERNION'; pb.rotation_quaternion = (m.inverted() @ R @ m).to_quaternion()
rot("jaw", x=20); bpy.context.view_layer.update(); shot("head-scream", 10, (0,-.1,2.40), 1.3, (900,800)); rot("jaw")
rot("spine", x=8); rot("chest", x=10, y=-3); rot("neck", x=-6, y=6); rot("head", x=-14, y=8); rot("jaw", x=14)
rot("upper_arm.L", x=-30, y=10); rot("upper_arm.R", x=-18, y=-6); rot("forearm.L", x=-30); rot("forearm.R", x=-24)
rot("thigh.L", x=-12); rot("shin.L", x=16); rot("thigh.R", x=6); rot("shin.R", x=8)
bpy.context.view_layer.update(); shot("posed", -22, (0,-.05,1.36), 6.6, (860,1200))
for pb in rig.pose.bones: pb.rotation_quaternion = (1,0,0,0)
bpy.ops.wm.save_as_mainfile(filepath=f"{OUT}/screamer.blend"); log("done")
