"""Builds the grinning monster: sculpted mesh, teeth, claws, rig, previews, .blend and .glb.
Run: blender --background --factory-startup --python build_monster.py -- <output folder>
Units are metres. Z is up and the monster faces -Y (+Z in Godot)."""
import bpy, sys, os, math, time
import numpy as np
import openvdb as vdb
from mathutils import Vector, Matrix

OUT = sys.argv[sys.argv.index("--") + 1]
os.makedirs(OUT, exist_ok=True)
T0 = time.time()
def log(*a): print(f"[{time.time()-T0:6.1f}s]", *a, flush=True)
rng = np.random.default_rng(7302)
V = lambda *a: np.array(a, dtype=float)
unit = lambda v: v / np.linalg.norm(v)

VOX, BAND, SKIN_TRIS, TEX = 0.003, 0.05, 50000, 4096
LO, HI = V(-.90, -.50, -.03), V(.90, .36, 3.08)
SHAPE = tuple(np.ceil((HI - LO) / VOX).astype(int))
F = np.full(SHAPE, BAND, np.float32)

# ---------- distance field helpers ----------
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
def ell(c, r, k=.04): apply(c-r, c+r, lambda x, y, z: ell_d(x, y, z, c, r), k)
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
def bez(p, q, r, n=12):
    t = np.linspace(0, 1, n)[:, None]
    return (1-t)**2*p + 2*t*(1-t)*q + t*t*r
mx = lambda v, s: v * V(s, 1, 1)

# ---------- torso ----------
CH, CR = V(0, .01, 2.13), V(.185, .125, .27)
ell(CH, CR)
tube([V(0,.045,1.95), V(0,.055,1.82), V(0,.035,1.68)], [.07,.058,.075], .05)
ell(V(0, .02, 1.65), V(.115, .075, .085))
for s in (1, -1):
    tube([V(s*.03,.07,1.70), V(s*.12,.03,1.76), V(s*.135,-.035,1.70)], [.02,.022,.018], .03)
    cone(V(s*.135,-.035,1.70), V(s*.02,-.055,1.60), .016, .02, .03)
    for i in range(9):                                   # ribs, back to sternum
        z0 = 2.31 - i*.047; pts = []
        for a in np.linspace(0, 1, 14):
            th = math.radians(86 - 166*a); z = z0 - .085*math.sin(a*math.pi*.62) + .02*a
            w = math.sqrt(max(.12, 1 - ((z-CH[2])/CR[2])**2))
            if i > 6 and a > .74 - .12*(i-7): break      # floating ribs stop short
            pts.append(V(s*CR[0]*w*math.cos(th), CH[1] + CR[1]*w*math.sin(th), z))
        tube(pts, .0105, .009)
    cone(V(s*.018,-.105,2.315), V(s*.24,-.03,2.385), .015, .017, .022)     # clavicle
    plate(V(s*.205,.062,2.335), V(s*.066,.112,2.345), V(s*.092,.129,2.135), .0120, .034)      # shoulder blade
    stube([V(s*.035,.070,2.385), V(s*.090,.078,2.362), V(s*.150,.062,2.362), V(s*.225,.030,2.362)], [.034,.036,.036,.034], .045)  # muscle above it
    stube([V(s*.070,.122,2.305), V(s*.130,.112,2.335), V(s*.190,.072,2.368), V(s*.238,.030,2.378)], [.006,.0095,.012,.015], .024)  # its ridge
    stube([V(s*.094,.128,2.135), V(s*.150,.095,2.205), V(s*.215,.045,2.295)], [.010,.018,.026], .035)  # muscle to the arm
cone(V(0,-.108,2.30), V(0,-.108,2.02), .016, .010, .02)
def spine_at(z): return float(np.interp(z, [1.60,1.82,1.95,2.13,2.30,2.42,2.54], [.085,.110,.120,.142,.125,.085,.04]))
for i, z in enumerate(np.arange(1.62, 2.52, .041)):
    y = spine_at(z); cone(V(0,y-.01,z), V(0,y+.016,z-.008), .018, .010, .014)
tube([V(0,-.012 + .03*(z-1.66),z) for z in np.linspace(1.70,1.92,7)], [.028,.035,.028,.035,.028,.035,.028], .02)

# ---------- skin webbing ----------
for s in (1, -1):
    tube([V(s*.03,.03,2.50), V(s*.10,.035,2.42), V(s*.245,.02,2.365)], [.040,.036,.040], .05)
    tube([V(s*.05,-.045,2.27), V(s*.15,-.030,2.31), V(s*.235,.0,2.33)], [.055,.046,.042], .05)
    tube([V(s*.10,.06,2.18), V(s*.17,.045,2.27), V(s*.24,.025,2.33)], [.050,.044,.040], .05)
    tube([V(s*.05,.04,1.80), V(s*.085,.03,1.73), V(s*.10,.015,1.62)], [.050,.052,.056], .05)
# ---------- neck ----------
tube([V(0,.03,2.34), V(0,.015,2.44), V(0,-.03,2.60)], [.072,.058,.075], .045)
for i in range(8): ring(V(0, .018-.005*i, 2.375+.019*i), unit(V(0,.25,1)), .060, .0055, .009)
for s in (1, -1):
    tube([V(s*.022,-.095,2.325), V(s*.048,-.055,2.43), V(s*.085,-.04,2.56)], [.010,.011,.013], .012)
    tube([V(s*.10,-.012,2.385), V(s*.066,-.008,2.46), V(s*.078,.0,2.58)], [.010,.010,.013], .018)

# ---------- limbs ----------
J = {}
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
Z0 = V(0,0,0)
CLAWS = []
for s in (1, -1):
    sh, el, wr = V(s*.255,.015,2.345), V(s*.435,.04,1.86), V(s*.575,-.03,1.36)
    J[s] = dict(sh=sh, el=el, wr=wr)
    ball(sh, .050, .04); limb(sh, el, [(0,.046,Z0),(.3,.041,Z0),(.6,.033,Z0),(.88,.027,Z0),(1,.029,Z0)], seed=s*.7)
    ball(el, .031, .03); cone(el, el+V(s*.004,.030,.0), .022, .011, .025)
    limb(el, wr, [(0,.029,Z0),(.18,.036,Z0),(.38,.033,Z0),(.68,.024,Z0),(.92,.020,Z0),(1,.022,Z0)], seed=1+s*.5); ball(wr+V(s*.012,.0,.01), .020, .025)
    d = unit(wr - el); u = unit(np.cross(V(0,1,0), d)) ; u = u if u[0]*s > 0 else -u
    f = np.cross(d, u); f = f if f[1] < 0 else -f        # f points forward
    stube([wr, wr+d*.05, wr+d*.10, wr+d*.13], [.023,.029,.034,.033], .03)
    J[s]['palm'] = wr + d*.12; J[s]['fingers'] = []
    for n, (off, ang, L) in enumerate([(-.034,-.16,.95), (.002,.02,1.08), (.036,.20,.92), (-.034,-.80,.62)]):
        b0 = wr + d*(.12 if n < 3 else .045) + u*off
        dr = unit(d*math.cos(ang) + u*math.sin(ang)); pts = [b0]
        for seg, bend in ((.125,.04), (.105,.22), (.075,.42)):
            pts.append(pts[-1] + unit(dr + f*(bend-.05)) * seg * L)
        tube([wr + d*.03 + u*off*.4, b0], [.012,.014], .012)  # tendon over the hand
        stube([pts[0], (pts[0]+pts[1])/2, pts[1], (pts[1]+pts[2])/2, pts[2], (pts[2]+pts[3])/2, pts[3]], [.020,.0150,.0195,.0135,.0170,.0125,.0120], .012)
        J[s]['fingers'].append(pts); CLAWS.append((pts[-1] - (pts[-1]-pts[-2])*.12, unit(pts[-1]-pts[-2]), f, .085*L**.5, .0120))
    hp, kn, hk, ft = V(s*.095,.015,1.62), V(s*.160,-.085,1.08), V(s*.195,.105,.53), V(s*.232,.0,.095)
    J[s].update(hp=hp, kn=kn, hk=hk, ft=ft, toes=[])
    ball(hp, .060, .05); limb(hp, kn, [(0,.060,Z0),(.28,.060,V(s*.010,0,0)),(.58,.047,V(s*.004,0,0)),(.85,.037,Z0),(1,.039,Z0)], .04, s*.4)
    stube([V(s*.052,.070,1.755), V(s*.074,.090,1.685), V(s*.090,.088,1.610), V(s*.108,.052,1.525), V(s*.122,.015,1.43)], [.024,.044,.050,.036,.026], .026)  # lean glute, hip bone to thigh
    stube([V(s*.085,.050,1.52), V(s*.110,.022,1.36), V(s*.140,-.030,1.17)], [.030,.030,.018], .030)                                                    # back of the thigh
    ball(kn+V(0,-.014,.004), .040, .03); cone(kn+V(0,-.028,.018), kn+V(0,-.026,-.030), .024, .016, .025)      # knee cap
    limb(kn, hk, [(0,.037,Z0),(.15,.042,V(s*.004,.016,0)),(.30,.044,V(s*.005,.024,0)),(.52,.031,V(0,.010,0)),(.80,.0225,Z0),(1,.026,Z0)], .03, 2+s*.4)
    cone(hk+V(0,.006,.01), hk+V(0,.034,.012), .027, .020, .03)                                               # hock
    # foot: three tendon rays fan out under the skin from the ankle to the toes
    limb(hk, ft+V(0,.005,.05), [(0,.026,Z0),(.35,.022,Z0),(.7,.025,Z0),(1,.033,Z0)], .022, 3+s*.4, 1.2)
    stube([ft+V(0,.0,.03), ft+V(0,.030,-.025), ft+V(0,.058,-.062)], [.036,.034,.027], .045)                     # heel
    for n, (ang, L) in enumerate(((s*.20-.60,.94), (s*.20,1.12), (s*.20+.60,.94))):
        dr = V(math.sin(ang), -math.cos(ang), 0); sd = V(-dr[1], dr[0], 0)
        pts = [hk+V(0,-.012,-.03)+dr*.012, hk+(ft-hk)*.45+dr*.033, ft+V(0,0,.058)+dr*.060*L, ft+V(0,0,-.002)+dr*.118*L, ft+V(0,0,-.040)+dr*.180*L, ft+V(0,0,-.048)+dr*.232*L, ft+V(0,0,-.054)+dr*.278*L]
        stube(pts, [.012,.0150,.0185,.0235,.0325,.0245,.0235], .008)
        stube([p+V(0,0,q) for p, q in zip(pts[:5], (.006,.017,.022,.025,.030))], [.006,.0085,.0095,.0090,.007], .006)       # raised tendon
        ring(pts[-1]+dr*.004, unit(dr+V(0,0,-.25)), .019, .0075, .008)                                       # skin cuff round the claw
        J[s]['toes'].append([pts[3], pts[-1]]); CLAWS.append((pts[-1]-dr*.012, unit(dr+V(0,0,.22)), V(0,0,-1)*1.7, .135, .0225))
    for ang in (s*.20-.30, s*.20+.30):                                                                                  # webbing between toes
        dr = V(math.sin(ang), -math.cos(ang), 0); stube([ft+V(0,0,.07)+dr*.01, ft+V(0,0,.015)+dr*.075, ft+V(0,0,-.040)+dr*.125], [.024,.019,.012], .026)
log("body")

# ---------- head ----------
HC, HR = V(0,-.115,2.790), V(.245,.215,.172)          # face and brow
OC, OR = V(0,.035,2.800), V(.142,.170,.108)           # long, narrow back of the skull
JC, JR = V(0,-.160,2.665), V(.226,.170,.195)          # jaw
def head_d(x, y, z): return smin(smin(ell_d(x,y,z,HC,HR), ell_d(x,y,z,OC,OR), .085), ell_d(x,y,z,JC,JR), .06)
apply(np.minimum(np.minimum(HC-HR, JC-JR), OC-OR), np.maximum(np.maximum(HC+HR, JC+JR), OC+OR), head_d, .045)
AX, PHI = V(0,-.10), math.radians(80)
def surf(phi, z):                                         # head surface at an angle from the front
    lo, hi = 0., .45; dx, dy = math.sin(phi), -math.cos(phi)
    for _ in range(26):
        m = (lo+hi)/2
        if head_d(np.float64(AX[0]+dx*m), np.float64(AX[1]+dy*m), np.float64(z)) < 0: lo = m
        else: hi = m
    return V(AX[0]+dx*lo, AX[1]+dy*lo, z), V(dx, dy, 0)
corner = lambda t: 2.815 + .035*t                         # one corner higher: the lopsided grin
def z_up(t): return 2.690 + (corner(t)-2.690)*np.abs(t)**1.8 + .010*t
def z_lo(t): return 2.505 + (corner(t)-2.505)*np.abs(t)**2.5 + .010*t
def mouth_d(x, y, z):
    ph = np.arctan2(x-AX[0], -(y-AX[1])); t = ph/PHI; rho = np.sqrt((x-AX[0])**2+(y-AX[1])**2)
    tc = np.clip(t, -1.15, 1.15)
    return np.maximum(np.maximum(z-z_up(tc), z_lo(tc)-z)*.75, np.maximum(.085-rho, (np.abs(t)-1.0)*.3))
apply(V(-.33,-.42,2.47), V(.33,.02,2.90), mouth_d, .008, cut=True)
ts = np.sin(np.linspace(-1, 1, 49)*math.pi/2)
def edge(zf, dz, out):
    pts = []
    for t in ts:
        p, n = surf(t*PHI, float(zf(t))+dz*(1-abs(t)**4)); pts.append(p + n*(out + .030*abs(t)**7) + V(0,0,.014*abs(t)**7))
    return pts
tube(edge(z_up, .006, -.003), .0150+.004*np.abs(ts)**3, .014)
tube(edge(z_lo, -.008, -.004), .0185+.001*np.abs(ts)**3, .014)
for dz, r in ((.040,.0075), (.066,.0050)): tube(edge(z_up, dz, -.003), r*(.4+.6*np.abs(ts)), .014)
for dz, r in ((-.040,.0075),): tube(edge(z_lo, dz, -.004), r*(.4+.6*np.abs(ts)), .014)
EYES = []
def on_head(q):
    c = V(0,-.10,2.74); d = unit(q-c); lo, hi = 0., .5
    for _ in range(24):
        m = (lo+hi)/2; w = c+d*m
        if head_d(*w) < 0: lo = m
        else: hi = m
    return c+d*lo
for s in (1, -1):
    p, n = surf(s*math.radians(31), 2.868); n = unit(n + V(0,0,.30)); R = .066 if s > 0 else .060
    ring(p-n*.004, n, R+.008, .0155, .018); 
    e1 = unit(np.cross(n, V(0,0,1))); e2 = np.cross(n, e1)
    for k, (dr, rr) in enumerate(((.030,.0085), (.047,.0065), (.063,.0045))):
        an = np.linspace(0, 2*math.pi, 41)
        tube([on_head(p + (e1*math.cos(a) + e2*math.sin(a)*(1+.10*k))*(R+dr)) for a in an], [rr*(.55+.45*abs(math.sin(a*1.5+k+s))) for a in an], .012)
    a, b = p+n*.03, p-n*.075; EYES.append((a, b, R))
    cone(a, b, R, R*.8, .008, cut=True)
# skull shape behind the face
stube([V(0,.018,2.40), V(0,.018,2.50), V(0,.028,2.62), V(0,.060,2.74)], [.064,.062,.069,.082], .04)      # solid neck muscle behind the tendons
for s in (1, -1):
    ell_c, ell_r = V(s*.232,.035,2.835), V(.085,.085,.070)                                       # sunken temple
    apply(ell_c-ell_r, ell_c+ell_r, lambda x, y, z: ell_d(x, y, z, ell_c, ell_r), .055, cut=True)
    hd = lambda *p: on_head(V(*p))
    stube([hd(s*.20,-.06,2.90), hd(s*.17,.04,2.89), hd(s*.12,.13,2.86), hd(s*.04,.21,2.82)], [.007,.010,.010,.008], .022)   # ridge along the skull
    stube([hd(s*.25,-.07,2.76), hd(s*.22,-.01,2.68), hd(s*.17,-.03,2.58), hd(s*.10,-.12,2.50)], [.011,.015,.014,.008], .026)  # jaw line
    for dx, ys in ((.030,(.135,.099,.079,.082)), (.074,(.095,.056,.044,.055))):                                                    # tendons, skull to neck
        stube([V(s*dx*1.15,ys[0],2.735), V(s*dx,ys[1],2.62), V(s*(dx*.8+.008),ys[2],2.50), V(s*(dx*.9+.02),ys[3],2.40)], [.012,.010,.010,.007], .016)
    for n in range(3):                                                                            # skin folds at the back
        stube([hd(s*.005,.20,2.755-.026*n), hd(s*.07,.17,2.748-.026*n), hd(s*.14,.09,2.752-.026*n)], [.0065,.006,.003], .012)
stube([on_head(V(0,y,z)) for y, z in ((-.10,2.99),(0,2.95),(.10,2.92),(.20,2.84))], [.004,.008,.010,.007], .022)               # crest
for n, z in enumerate((2.545,2.590,2.635)): cone(V(0,.066+.012*n,z), V(0,.090+.012*n,z-.006), .015, .009, .014)              # last neck bones
log("head")

# ---------- skin relief ----------
idx = np.nonzero(np.abs(F) < .016)
x, y, z = (LO[n] + idx[n]*VOX for n in range(3))
warp = .6*np.sin(11*z+3*x) + .5*np.sin(23*y-7*z)
rel = np.where(z > 1.6, 1., .35)*(.0006*np.sin(62*x+4*warp+9*z)*np.sin(57*y-3*warp+14*z) + .0005*np.sin(131*x+21*z+5*warp)*np.sin(117*z-80*y+4*warp))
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
log("sculpt:", len(pts), "points;", len(ids)-1, "loose pieces dropped")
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
body = high.copy(); body.data = high.data.copy(); body.name = body.data.name = "Monster"; scn.collection.objects.link(body); activate(body)
md = body.modifiers.new("d", 'DECIMATE'); md.ratio = SKIN_TRIS / (2*len(quads)); md.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier="d"); bpy.ops.object.shade_smooth()
log("game mesh:", len(body.data.polygons), "triangles")

def spike(base, d, bend, L, r, sides=7, rings=5):
    d = unit(d); u = unit(np.cross(d, bend if abs(unit(bend) @ d) < .95 else V(1,0,.1))); w = np.cross(d, u); v = []
    for i in range(rings):
        t = i/rings; c = base + d*L*t + bend*L*.22*t*t; q = r*(1-t)**.75
        v += [c + (u*math.cos(a)+w*math.sin(a))*q for a in np.linspace(0, 2*math.pi, sides, endpoint=False)]
    v.append(base + d*L + bend*L*.22); f = []
    for i in range(rings-1):
        for j in range(sides): k = (j+1) % sides; f.append([i*sides+j, i*sides+k, (i+1)*sides+k, (i+1)*sides+j])
    f += [[(rings-1)*sides+j, (rings-1)*sides+(j+1) % sides, rings*sides]*1 for j in range(sides)]
    return v, f
def spikes(name, items):
    v, f = [], []
    for it in items:
        a, b = spike(*it); f += [[i+len(v) for i in q] for q in b]; v += a
    me = bpy.data.meshes.new(name); me.from_pydata([list(p) for p in v], [], f)
    o = bpy.data.objects.new(name, me); scn.collection.objects.link(o); activate(o)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
    bpy.ops.object.shade_smooth(); return o
def teeth(up, n):
    out = []
    for t in np.linspace(-.90, .90, n) + rng.uniform(-.012, .012, n):
        gap = float(z_up(t)-z_lo(t)); L = min(rng.uniform(.062,.122)*(1-.30*abs(t)), gap*(.66 if up else .50))
        if L < .012: continue
        p, o = surf(t*PHI, float(z_up(t) if up else z_lo(t))); side = V(-o[1], o[0], 0); sg = -1 if up else 1
        out.append((p - o*rng.uniform(.010,.022) - V(0,0,sg*.010), V(0,0,sg) + side*rng.normal(0,.20) - o*rng.uniform(-.05,.16), -o + side*rng.normal(0,.6), L+.010, rng.uniform(.0075,.0112)))
    return out
t_up, t_lo = spikes("TeethUpper", teeth(True, 38)), spikes("TeethLower", teeth(False, 34))
claws = spikes("Claws", CLAWS)

# ---------- colour (vertex colours, so it survives export) ----------
def paint(o, col):
    at = o.data.color_attributes.new("Col", 'FLOAT_COLOR', 'POINT'); c = np.ones((len(o.data.vertices), 4), np.float32); c[:, :3] = col; at.data.foreach_set("color", c.ravel())
def arr(o, what): a = np.empty(len(o.data.vertices)*3, np.float32); o.data.vertices.foreach_get(what, a); return a.reshape(-1, 3).astype(float)
P, N = arr(high, "co"), arr(high, "normal")
def sample(q): i = np.clip(np.rint((q-LO)/VOX).astype(int), 0, np.array(SHAPE)-1); return F[i[:, 0], i[:, 1], i[:, 2]]
ao = np.clip(.5*sample(P+N*.012)/.012 + .5*sample(P+N*.036)/.036, 0, 1)
step = lambda a, b, v: (lambda t: t*t*(3-2*t))(np.clip((v-a)/(b-a), 0, 1))
x, y, z = P.T
mott = .5 + .25*np.sin(13*x+5*np.sin(7*z))*np.sin(11*y+5*z) + .25*np.sin(23*z+17*x+3*np.sin(9*y))*np.sin(29*y-13*x)
val = .035 + .40*ao**2.4; val *= .78 + .30*mott; val *= .45 + .55*step(.7, 2.5, z); val += .10*step(2.5, 2.8, z)*ao
def surf_rho(x, y, z):
    out = np.zeros(len(x)); i = np.nonzero((z > 2.48) & (z < 2.92))[0]; rr = np.maximum(np.hypot(x[i], y[i]-AX[1]), 1e-6); dx, dy = x[i]/rr, (y[i]-AX[1])/rr; lo, hi = np.zeros(len(i)), np.full(len(i), .45)
    for _ in range(22):
        m = (lo+hi)/2; inn = head_d(AX[0]+dx*m, AX[1]+dy*m, z[i]) < 0; lo, hi = np.where(inn, m, lo), np.where(inn, hi, m)
    out[i] = lo; return out
rho = np.hypot(x, y-AX[1]); skin_r = np.where((z > 2.48) & (z < 2.92), 1, 0)
inside = skin_r * step(.018, .005, mouth_d(x, y, z)) * step(.004, .024, surf_rho(x, y, z) - rho)
for a, b, R in EYES: inside = np.maximum(inside, step(.020, .003, cone_d(x, y, z, a, b, R, R*.8)) * step(.012, .050, (a-P) @ unit(a-b)))
val = val*(1-inside) + .0015*inside
paint(high, np.column_stack([val*.95, val*.985, val*1.04]))
def shade(o, root, tip):
    n = len(o.data.vertices); k = np.minimum((np.arange(n) % 36)//7, 5)/5
    paint(o, np.outer(1-k, root) + np.outer(k, tip))
for o in (t_up, t_lo): shade(o, V(.20,.19,.17), V(.72,.71,.66))
shade(claws, V(.07,.07,.075), V(.015,.015,.018))
def material(name, rough, spec):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; p = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    c = nt.nodes.new('ShaderNodeVertexColor'); c.layer_name = "Col"; nt.links.new(c.outputs['Color'], p.inputs['Base Color'])
    p.inputs['Roughness'].default_value = rough; p.inputs['Specular IOR Level'].default_value = spec; return m
skin, bone, horn = material("Skin", .62, .35), material("Teeth", .30, .5), material("Claw", .35, .5)
for o, m in ((t_up, bone), (t_lo, bone), (claws, horn)): o.data.materials.append(m)

# ---------- skeleton ----------
B = [("root", None, V(0,0,0), V(0,0,.2)), ("hips", "root", V(0,.03,1.62), V(0,.05,1.80)), ("spine", "hips", V(0,.05,1.80), V(0,.05,2.02)),
     ("chest", "spine", V(0,.05,2.02), V(0,.03,2.34)), ("neck", "chest", V(0,.03,2.34), V(0,-.02,2.56)), ("head", "neck", V(0,-.02,2.56), V(0,-.08,2.96)),
     ("jaw", "head", V(0,-.06,2.77), V(0,-.30,2.53))]
for s, e in ((1, ".L"), (-1, ".R")):
    j = J[s]
    B += [("shoulder"+e, "chest", V(s*.03,.0,2.34), j['sh']), ("upper_arm"+e, "shoulder"+e, j['sh'], j['el']), ("forearm"+e, "upper_arm"+e, j['el'], j['wr']), ("hand"+e, "forearm"+e, j['wr'], j['palm']),
          ("thigh"+e, "hips", j['hp'], j['kn']), ("shin"+e, "thigh"+e, j['kn'], j['hk']), ("foot"+e, "shin"+e, j['hk'], j['ft'])]
    for n, p in zip(("finger1", "finger2", "finger3", "thumb"), j['fingers']):
        for i in range(3): B.append((f"{n}_{i+1}{e}", "hand"+e if i == 0 else f"{n}_{i}{e}", p[i], p[i+1]))
    for n, p in enumerate(j['toes'], 1): B.append((f"toe{n}{e}", "foot"+e, p[0], p[-1]))
ad = bpy.data.armatures.new("MonsterRig"); rig = bpy.data.objects.new("MonsterRig", ad); scn.collection.objects.link(rig); activate(rig)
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
        if n.startswith(("upper_arm", "forearm", "hand")): D[:, i] += .30*step(.245, .200, ax_)*step(2.335, 2.275, pz)*step(1.75, 1.85, pz)
        if n.startswith("shoulder"): D[:, i] += .30*step(2.300, 2.235, pz)*step(.260, .215, ax_)
    x, y, z = P.T; inhead = step(2.50, 2.57, z + .25*np.clip(-y-.12, 0, .2))
    soft = np.where(z > 1.5, .022, .016); soft = np.where(np.abs(x) > .52, .006, soft)
    W = np.exp(-(D - D.min(1, keepdims=True))/soft[:, None])
    h = names.index("head"); W /= W.sum(1, keepdims=True); W *= (1-inhead)[:, None]; W[:, h] += inhead
    t = np.arctan2(x, -(y-AX[1]))/PHI; tc = np.clip(t, -1, 1); mid = .5*(z_up(tc)+z_lo(tc))
    jw = step(.012, -.012, z-mid) * step(1.12, .80, np.abs(t)) * step(2.44, 2.50, z + .25*np.clip(-y-.12, 0, .2)) * step(.02, .08, np.hypot(x, y-AX[1]))
    W *= (1-jw)[:, None]; W[:, names.index("jaw")] += jw
    drop = np.argsort(W, 1)[:, :-4]; np.put_along_axis(W, drop, 0, 1); return W/W.sum(1, keepdims=True)
def skin_to(o, W):
    for i, n in enumerate(names):
        vg = o.vertex_groups.new(name=n)
        for v in np.nonzero(W[:, i] > .003)[0]: vg.add([int(v)], float(W[v, i]), 'REPLACE')
    o.parent = rig; o.modifiers.new("Armature", 'ARMATURE').object = rig
skin_to(body, weights(arr(body, 'co'))); skin_to(t_up, weights(arr(t_up, "co"), "head")); skin_to(t_lo, weights(arr(t_lo, "co"), "jaw"))
cw = np.zeros((len(claws.data.vertices), len(B))); tips = [f"{n}_3{e}" if n[0] != 't' or n == 'thumb' else n+e for e in (".L", ".R") for n in ("finger1","finger2","finger3","thumb","toe1","toe2","toe3")]
for i, n in enumerate(tips): cw[i*36:(i+1)*36, names.index(n)] = 1
skin_to(claws, cw); log("rigged:", len(B), "bones")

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
            q = np.column_stack([p @ u, p @ w, (p @ a)*al]) + 3.1*(i % 7)*(1 if al == .16 else 0)*0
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
fib, fine = noise(95, 6, .6), noise(330, 4); c1, c2 = creases(48, .16), creases(135, .22)
hgt = mth('ADD', mth('ADD', mth('MULTIPLY', fib, 1.35), mth('MULTIPLY', c1, .13)), mth('ADD', mth('MULTIPLY', c2, .12), mth('MULTIPLY', fine, .22)))
bump = node('ShaderNodeBump'); bump.inputs['Strength'].default_value = .85; bump.inputs['Distance'].default_value = .0042; L_(hgt, bump.inputs['Height']); L_(bump.outputs[0], bs.inputs['Normal'])
tone = mth('MULTIPLY', mth('ADD', .98, mth('MULTIPLY', c1, .22)), mth('MULTIPLY', mth('ADD', .90, mth('MULTIPLY', c2, .20)), mth('ADD', .25, mth('MULTIPLY', fib, 1.55))))
sc = node('ShaderNodeVectorMath', operation='SCALE'); L_(vc.outputs['Color'], sc.inputs[0]); L_(tone, sc.inputs['Scale'])
em = node('ShaderNodeEmission'); L_(sc.outputs[0], em.inputs['Color']); outn = next(n for n in N_ if n.type == 'OUTPUT_MATERIAL')
high.data.materials.clear(); high.data.materials.append(skin)
activate(body); body.data.materials.clear()
for c in list(body.data.color_attributes): body.data.color_attributes.remove(c)
def unwrap(angle):
    """Lays the skin out flat and returns the share of used texture that two faces both claim (they would bake over each other)."""
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=.0010); bpy.ops.object.mode_set(mode='OBJECT')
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
    if tried[angle] < 3e-5: break      # clean enough; smaller angles waste texture and blur the skin
best = min(tried, key=tried.get)
if best != angle: unwrap(best)
log("layout kept:", best, "degrees")
final = bpy.data.materials.new("MonsterSkin"); final.use_nodes = True; body.data.materials.append(final); fn_ = final.node_tree; fb = next(n for n in fn_.nodes if n.type == 'BSDF_PRINCIPLED')
fb.inputs['Roughness'].default_value = .52; fb.inputs['Specular IOR Level'].default_value = .4
scn.render.engine = 'CYCLES'; scn.cycles.samples = 1; scn.cycles.device = 'CPU'
from mathutils.bvhtree import BVHTree
_t = BVHTree.FromObject(high, bpy.context.evaluated_depsgraph_get()); bad = [p.index for p in body.data.polygons if (lambda h: h[1] is not None and h[1].dot(p.normal) < 0)(_t.find_nearest(p.center))]
log("faces pointing the wrong way:", len(bad), "near", [tuple(round(c, 2) for c in body.data.polygons[i].center) for i in bad[:6]])
bk = scn.render.bake; bk.use_selected_to_active = True; bk.cage_extrusion = .004; bk.max_ray_distance = .010; bk.margin = 8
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
meshes = [body, t_up, t_lo, claws]
log("total triangles:", sum(len(p.vertices)-2 for o in meshes for p in o.data.polygons))
bpy.ops.object.select_all(action='DESELECT')
for o in meshes+[rig]: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/monster.glb", export_format='GLB', use_selection=True, export_tangents=True); log("glb")

# ---------- previews ----------
def light(loc, at, e, size, col=(1,1,1)):
    l = bpy.data.lights.new("L", 'AREA'); l.energy, l.size, l.color = e, size, col; o = bpy.data.objects.new("L", l); o.location = loc
    o.rotation_euler = (Vector(at)-Vector(loc)).to_track_quat('-Z', 'Y').to_euler(); scn.collection.objects.link(o); return o
w = bpy.data.worlds.new("W"); scn.world = w; w.use_nodes = True; next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND').inputs[0].default_value = (.010,.0105,.012,1)
key = light((-2.2,-3.2,4.0), (0,0,2), 120, .7); rimL = light((2.6,2.4,3.4), (0,0,1.8), 200, 1., (.8,.9,1)); light((-2.6,2.2,2.2), (0,0,1.6), 110, 1., (.8,.9,1)); light((2.8,-2.6,1.2), (0,0,1.6), 10, 2.)
fl = obj_from("Floor", [(-60,-60,0),(60,-60,0),(60,60,0),(-60,60,0)], [(0,1,2,3)]); fm = bpy.data.materials.new("Floor"); fm.use_nodes = True
next(n for n in fm.node_tree.nodes if n.type == 'BSDF_PRINCIPLED').inputs['Base Color'].default_value = (.03,.03,.033,1); fl.data.materials.append(fm); q = next(n for n in fm.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); q.inputs['Roughness'].default_value = 1; q.inputs['Specular IOR Level'].default_value = 0
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scn.collection.objects.link(cam); scn.camera = cam
r = scn.render; r.engine = 'BLENDER_EEVEE'; scn.eevee.taa_render_samples = 32; r.image_settings.file_format = 'PNG'; scn.view_settings.look = 'AgX - Medium High Contrast' if 'AgX' in scn.view_settings.view_transform else 'None'
def shot(name, az, at, dist, size, lens=70, h=0.):
    a = math.radians(az); loc = Vector((math.sin(a)*dist, -math.cos(a)*dist, at[2]+h)); cam.location = loc + Vector((at[0], at[1], 0)); cam.data.lens = lens
    cam.rotation_euler = (Vector(at)-cam.location).to_track_quat('-Z', 'Y').to_euler(); r.resolution_x, r.resolution_y = size; r.filepath = f"{OUT}/{name}.png"; bpy.ops.render.render(write_still=True); log(name)
shot('feet', 24, (0,-.08,.27), 2.1, (1100,800), h=.30); shot('head_side', 90, (0,-.06,2.70), 2.2, (900,800)); shot('head_back', 180, (0,0,2.70), 2.2, (900,800)); shot('head_back34', 140, (0,0,2.70), 2.2, (900,800)); shot('hips_back', 180, (0,0,1.55), 2.8, (900,800)); shot('hips_side', 112, (0,0,1.55), 2.8, (900,800)); shot('back_upper', 158, (0,.05,2.22), 2.5, (1000,900), h=.15); shot('legs', -28, (0,0,.85), 4.6, (800,1100))
for n, a in (("front",0), ("side",90), ("back",180)): shot(n, a, (0,0,1.50), 7.2, (760,1100))
shot('head_front', 0, (0,-.1,2.72), 2.0, (900,800)); shot('head_34', 38, (0,-.1,2.72), 2.0, (900,800))
def rot(b, x=0, y=0, z=0):                                # rotate about world axes
    pb = rig.pose.bones[b]; m = pb.bone.matrix_local.to_3x3(); R = (Matrix.Rotation(math.radians(z),3,'Z') @ Matrix.Rotation(math.radians(y),3,'Y') @ Matrix.Rotation(math.radians(x),3,'X'))
    pb.rotation_mode = 'QUATERNION'; pb.rotation_quaternion = (m.inverted() @ R @ m).to_quaternion()
rot("jaw", x=14); bpy.context.view_layer.update(); shot("head_jaw_open", 12, (0,-.1,2.70), 2.0, (900,800)); rot("jaw")
rot("spine", x=9); rot("chest", x=8, y=-4); rot("neck", x=-8, y=8); rot("head", x=-6, y=13); rot("upper_arm.L", x=-14, y=8); rot("upper_arm.R", x=10, y=-6); rot("forearm.L", x=-16); rot("forearm.R", x=-10)
rot("thigh.L", x=-9); rot("shin.L", x=8); rot("thigh.R", x=7); rot("shin.R", x=-3); rot("jaw", x=3)
bpy.context.view_layer.update(); shot("posed", -18, (0,-.05,1.50), 7.2, (860,1200))
for pb in rig.pose.bones: pb.rotation_quaternion = (1,0,0,0)
bpy.ops.wm.save_as_mainfile(filepath=f"{OUT}/monster.blend"); log("done")
