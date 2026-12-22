"""Builds the dreamer's own forearms and hands, as you see them in first person (CR18).
Sculpted right arm (forearm, palm, four fingers, thumb, nails, knuckles, tendons, veins),
mirrored for the left; a skeleton with a bone for every finger joint; baked skin
colour and normal maps; previews; .blend and .glb.
Run: blender --background --factory-startup --python build_hands.py -- <output folder>
Units are metres. Z is up and the arm points along +Y (forward, -Z in Godot). The right
hand rests neutral: palm facing -X (inwards), thumb up, fingers forward and a little
curled. The game bends every joint itself (src/house/fp_arms.gd)."""
import bpy, sys, os, math, time
import numpy as np
import openvdb as vdb
from mathutils import Vector, Matrix

OUT = sys.argv[sys.argv.index("--") + 1]
os.makedirs(OUT, exist_ok=True)
T0 = time.time()
def log(*a): print(f"[{time.time()-T0:6.1f}s]", *a, flush=True)
rng = np.random.default_rng(1818)
V = lambda *a: np.array(a, dtype=float)
unit = lambda v: v / np.linalg.norm(v)

VOX, BAND, SKIN_TRIS, TEX = 0.0008, 0.012, 26000, 2048
if os.environ.get("HANDS_QUICK"): VOX, TEX = 0.0014, 1024      # draft: coarser, faster
LO, HI = V(-.075, -.03, -.075), V(.06, .43, .095)              # the right arm; the left is its mirror
SHAPE = tuple(np.ceil((HI - LO) / VOX).astype(int))
F = np.full(SHAPE, BAND, np.float32)

# ---------- distance field helpers (as in build_screamer.py) ----------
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

step = lambda a, b, v: (lambda t: t*t*(3-2*t))(np.clip((v-a)/(b-a), 0, 1))

# ================= the right arm =================
W = V(0, .255, 0)                                          # the wrist; the elbow is at the origin
def forearm_d(x, y, z):
    """Round at the elbow, flat and wide at the wrist (wide across Z, the palm's plane)."""
    t = np.clip(y / W[1], 0, 1)
    rx = .041 - .021*t**1.1 + .004*np.exp(-((t-.22)/.16)**2)
    rz = .045 - .017*t**1.3 + .006*np.exp(-((t-.18)/.14)**2)*(z > 0)
    q = np.sqrt((x/rx)**2 + (z/rz)**2)
    side = (q - 1) * np.minimum(rx, rz)
    cap = np.maximum(-y, y - W[1] - .006)
    return np.maximum(side, cap).astype(np.float32)
apply(V(-.05, -.01, -.06), V(.05, W[1]+.01, .06), forearm_d, .01)
ball(W + V(.010, -.004, -.021), .0075, .008)                # the knob of the ulna, pinky side
ball(W + V(.006, -.008, .020), .006, .008)                  # and the radius, thumb side
for zz, xx in ((.012, .019), (-.006, .018), (.024, .012)):  # tendons down the back of the wrist
    stube([V(xx, .150, zz*.8), V(xx+.002, .215, zz), W + V(.012, .030, zz)], [.003, .0032, .0028], .006)
stube([V(.020, .06, .010), V(.026, .14, .016), V(.020, .22, .010), V(.014, .262, .018)], [.0022, .0024, .0022, .0018], .004)   # a vein
stube([V(-.018, .10, .030), V(-.020, .18, .024), V(-.016, .240, .016)], [.0018, .002, .0016], .004)

# ---------- palm and back of the hand ----------
ell(V(.000, .304, .002), V(.0150, .052, .043), .014)          # the palm: a flattened round, not a box
ell(V(.004, .330, .004), V(.0125, .026, .045), .010)          # wider across the knuckles
ell(V(-.021, .306, .000), V(.008, .028, .022), .008, cut=True) # the hollow of the palm
stube([W + V(0, -.004, 0), W + V(-.002, .020, .001), V(-.002, .282, .002)], [.020, .021, .022], .014)   # wrist into palm
ell(V(-.012, .282, .022), V(.013, .027, .016), .012)       # the ball of the thumb
ell(V(-.010, .300, -.027), V(.010, .036, .011), .010)      # the heel of the hand, pinky side
FING = {  # name: knuckle, (proximal, middle, distal) lengths, base radius, spread
    "index":  (V(.0, .348, .029), (.044, .026, .022), .0100, .05),
    "middle": (V(.0, .352, .010), (.048, .029, .024), .0102, .0),
    "ring":   (V(.0, .348, -.009), (.045, .027, .023), .0096, -.04),
    "pinky":  (V(.0, .338, -.027), (.035, .021, .020), .0084, -.10),
}
REST_CURL = (.14, .20, .12)                                  # radians at each joint, towards the palm
J, NAILS = {}, []
def chain(base, d0, lengths, curls, toward):
    """Joint positions down a finger: each joint turns the direction towards `toward` (the palm side)."""
    pts, d = [base], unit(d0)
    for L, a in zip(lengths, curls):
        d = unit(d*math.cos(a) + unit(toward - d*(toward @ d))*math.sin(a))
        pts.append(pts[-1] + d*L)
    return pts
for name, (kb, lens, r0, spread) in FING.items():
    d0 = unit(V(0, 1, spread))
    pts = chain(kb, d0, lens, REST_CURL, V(-1, 0, 0))
    J[name] = pts
    rads = [r0, r0*.90, r0*.84, r0*.74]
    ball(kb + V(.006, -.002, 0), r0*1.05, .006)              # the knuckle on the back of the hand
    stube([W + V(.011, .03, kb[2]*.35), (W + kb)/2 + V(.012, .02, kb[2]*.8), kb + V(.009, -.006, 0)], [.0024, .0028, .0026], .005)   # its tendon
    mids = [(pts[i] + pts[i+1])/2 for i in range(3)]
    path = [pts[0] - unit(pts[1]-pts[0])*.008, pts[0], mids[0], pts[1], mids[1], pts[2], mids[2], pts[3] - unit(pts[3]-pts[2])*rads[3]*.9]
    stube(path, [r0*1.02, r0, r0*.90, rads[1]*1.03, rads[1]*.92, rads[2]*1.02, rads[2]*.92, rads[3]*.95], .005)
    ell(pts[1] - unit(pts[1]-pts[0])*.012 + V(-rads[1]*.55, 0, 0), V(.005, .011, rads[1]*.8), .006)   # pads on the palm side
    tip = unit(pts[3] - pts[2])
    NAILS.append((pts[3] - tip*.0085 + V(rads[3]*.80, 0, 0), tip, rads[3]))
# webbing between the fingers
for a_, b_ in (("index", "middle"), ("middle", "ring"), ("ring", "pinky")):
    stube([(J[a_][0] + J[b_][0])/2 + V(-.002, .004, 0), (J[a_][1]*.35 + J[a_][0]*.65 + J[b_][1]*.35 + J[b_][0]*.65)/2 + V(-.003, 0, 0)], [.0060, .0042], .006)
# the thumb: metacarpal from the wrist, then two joints
T = [V(-.005, .262, .022), V(-.020, .298, .046), V(-.029, .330, .056), V(-.034, .354, .059)]
J["thumb"] = T
stube([T[0], (T[0]+T[1])/2, T[1], (T[1]+T[2])/2, T[2], (T[2]+T[3])/2, T[3] - unit(T[3]-T[2])*.008], [.0140, .0122, .0108, .0098, .0100, .0092, .0082], .006)
stube([T[0] + V(-.004, -.004, -.006), (T[0] + T[1])/2 + V(-.010, 0, -.004), T[1] + V(-.004, 0, -.008)], [.009, .010, .008], .010)   # web of the thumb
tip = unit(T[3] - T[2])
nside = unit(np.cross(tip, V(1, 0, 0)))                      # the thumbnail faces out of the palm, upwards and back
NAILS.append((T[3] - tip*.0085 + unit(V(.55, .0, .85))*.0080, tip, .0090))
log("arm")

# ---------- nails: raised a hair above the skin ----------
for c, along, r in NAILS:
    side = unit(np.cross(along, V(1, 0, 0) if abs(along[0]) < .9 else V(0, 0, 1)))
    ell(c, np.abs(along)*.0080 + np.abs(side)*r*.75 + .0016, .002)
# ---------- skin relief: fine creases, pores ----------
idx = np.nonzero(np.abs(F) < .004)
x, y, z = (LO[n] + idx[n]*VOX for n in range(3))
rel = .00012*np.sin(900*x + 40*np.sin(300*z))*np.sin(820*y + 30*np.sin(260*x)) + .00008*np.sin(1700*z + 2100*y)
F[idx] += rel.astype(np.float32)
g = vdb.FloatGrid(BAND); g.copyFromArray(F); g.transform = vdb.createLinearTransform(VOX)
pts, tris, quads = g.convertToPolygons(isovalue=0., adaptivity=0.)
pts = pts.astype(float) + LO
if len(tris): quads = np.vstack([quads, np.column_stack([tris, tris[:, 2]])])
lab = np.arange(len(pts))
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
arm = high.copy(); arm.data = high.data.copy(); arm.name = arm.data.name = "ArmR"; scn.collection.objects.link(arm); activate(arm)
md = arm.modifiers.new("d", 'DECIMATE'); md.ratio = SKIN_TRIS / (2*len(quads)); md.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier="d"); bpy.ops.object.shade_smooth()
log("game mesh:", len(arm.data.polygons), "triangles a hand")

# ---------- colour ----------
def arr(o, what): a = np.empty(len(o.data.vertices)*3, np.float32); o.data.vertices.foreach_get(what, a); return a.reshape(-1, 3).astype(float)
P, N = arr(high, "co"), arr(high, "normal")
def sample(q): i = np.clip(np.rint((q-LO)/VOX).astype(int), 0, np.array(SHAPE)-1); return F[i[:, 0], i[:, 1], i[:, 2]]
ao = np.clip(.5*sample(P+N*.0025)/.0025 + .5*sample(P+N*.008)/.008, 0, 1)
lin = lambda *c: V(*c)**2.2                                  # Godot shows vertex and baked colours as sRGB
SKIN, PALM, NAIL, CREASE = lin(.42, .27, .19), lin(.62, .44, .34), lin(.74, .58, .52), lin(.30, .19, .13)
x, y, z = P.T
palm_side = step(.15, -.55, N[:, 0]) * step(.235, .27, y)
col = np.outer(1 - palm_side, SKIN) + np.outer(palm_side, PALM)
mott = .5 + .25*np.sin(140*x + 9*np.sin(60*y))*np.sin(120*z + 50*y) + .25*np.sin(260*y + 170*z)*np.sin(230*x)
col *= (.90 + .14*mott)[:, None]
col = col*(.55 + .45*ao**1.2)[:, None]
knuckles = np.zeros(len(P))
for name, pts_ in J.items():
    for jp in pts_[1:3]:
        knuckles = np.maximum(knuckles, step(.009, .003, np.linalg.norm(P - jp, axis=1)) * step(-.2, .5, N[:, 0]))
col = col*(1 - .25*knuckles)[:, None] + np.outer(.25*knuckles, CREASE)
nail = np.zeros(len(P))
for c_, along, r in NAILS:
    nail = np.maximum(nail, step(.0072, .0048, np.linalg.norm(P - c_, axis=1)))
col = col*(1 - nail)[:, None] + np.outer(nail, NAIL)
def paint(o, c):
    at = o.data.color_attributes.new("Col", 'FLOAT_COLOR', 'POINT'); a = np.ones((len(o.data.vertices), 4), np.float32); a[:, :3] = c; at.data.foreach_set("color", a.ravel())
paint(high, col)

# ---------- skeleton: a forearm, a hand and three bones a finger ----------
NAMES = ("index", "middle", "ring", "pinky", "thumb")
def bones_for(sfx, mirror):
    m = V(-1, 1, 1) if mirror else V(1, 1, 1)
    hand_tip = V(0, .348, .002)
    out = [("forearm"+sfx, None, V(0, 0, 0)*m, W*m), ("hand"+sfx, "forearm"+sfx, W*m, hand_tip*m)]
    for n in NAMES:
        p = J[n]
        for i in range(3): out.append((f"{n}_{i+1}{sfx}", "hand"+sfx if i == 0 else f"{n}_{i}{sfx}", p[i]*m, p[i+1]*m))
    return out
B = bones_for(".R", False) + bones_for(".L", True)
ad = bpy.data.armatures.new("Arms"); rig = bpy.data.objects.new("Arms", ad); scn.collection.objects.link(rig); activate(rig)
bpy.ops.object.mode_set(mode='EDIT')
for n, par, h, t in B:
    b = ad.edit_bones.new(n); b.head, b.tail = h, t
    if par: b.parent = ad.edit_bones[par]
bpy.ops.object.mode_set(mode='OBJECT')
names = [b[0] for b in B]
RB = bones_for(".R", False)
def weights(Pq):
    """Each finger's skin follows that finger only; palm the hand; the wrist blends."""
    D = np.stack([cone_d(Pq[:, 0], Pq[:, 1], Pq[:, 2], h, t, 0, 0) for _, _, h, t in RB], 1)
    soft = np.where(Pq[:, 1] < .29, .010, .0028)
    W_ = np.exp(-(D - D.min(1, keepdims=True))/soft[:, None])
    # a finger bone only claims skin past its own knuckle
    for i, (n, *_r) in enumerate(RB):
        if n.endswith("_1.R") and not n.startswith("thumb"):
            W_[:, i] *= step(FING[n.split("_")[0]][0][1] - .010, FING[n.split("_")[0]][0][1] + .004, Pq[:, 1])
    drop = np.argsort(W_, 1)[:, :-4]; np.put_along_axis(W_, drop, 0, 1); return W_/np.maximum(W_.sum(1, keepdims=True), 1e-9)
def skin_to(o, Wt, sfx):
    for i, (n, *_r) in enumerate(RB):
        vg = o.vertex_groups.new(name=n.replace(".R", sfx))
        for v in np.nonzero(Wt[:, i] > .003)[0]: vg.add([int(v)], float(Wt[v, i]), 'REPLACE')
    o.parent = rig; o.modifiers.new("Armature", 'ARMATURE').object = rig

# ---------- baked skin ----------
mat = bpy.data.materials.new("SkinBake"); mat.use_nodes = True; nt = mat.node_tree; N_ = nt.nodes; L_ = nt.links.new
bs = next(n for n in N_ if n.type == 'BSDF_PRINCIPLED'); outn = next(n for n in N_ if n.type == 'OUTPUT_MATERIAL')
vc = N_.new('ShaderNodeVertexColor'); vc.layer_name = "Col"
tc = N_.new('ShaderNodeTexCoord')
def noise(scale, detail):
    n = N_.new('ShaderNodeTexNoise'); L_(tc.outputs['Object'], n.inputs['Vector']); n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = detail; return n.outputs[0]
def vor(scale):
    v = N_.new('ShaderNodeTexVoronoi'); v.feature = 'DISTANCE_TO_EDGE'; L_(tc.outputs['Object'], v.inputs['Vector']); v.inputs['Scale'].default_value = scale; return v.outputs['Distance']
def mth(op, a, b):
    n = N_.new('ShaderNodeMath'); n.operation = op
    for i, v in enumerate((a, b)):
        if isinstance(v, (int, float)): n.inputs[i].default_value = v
        else: L_(v, n.inputs[i])
    return n.outputs[0]
pores, cells, blot = noise(900, 3), vor(420), noise(60, 4)
hgt = mth('ADD', mth('MULTIPLY', pores, .5), mth('MULTIPLY', mth('MINIMUM', mth('MULTIPLY', cells, 12.0), 1.0), .5))
bump = N_.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = .35; bump.inputs['Distance'].default_value = .0004; L_(hgt, bump.inputs['Height']); L_(bump.outputs[0], bs.inputs['Normal'])
tone = mth('ADD', .86, mth('MULTIPLY', mth('ADD', mth('MULTIPLY', blot, .5), mth('MULTIPLY', pores, .3)), .3))
sc = N_.new('ShaderNodeVectorMath'); sc.operation = 'SCALE'; L_(vc.outputs['Color'], sc.inputs[0]); L_(tone, sc.inputs['Scale'])
em = N_.new('ShaderNodeEmission'); L_(sc.outputs[0], em.inputs['Color'])
high.data.materials.append(mat)
activate(arm); arm.data.materials.clear()
for c_ in list(arm.data.color_attributes): arm.data.color_attributes.remove(c_)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=.003); bpy.ops.uv.pack_islands(rotate=True, margin=.004); bpy.ops.object.mode_set(mode='OBJECT')
final = bpy.data.materials.new("HandSkin"); final.use_nodes = True; arm.data.materials.append(final); fn_ = final.node_tree; fb = next(n for n in fn_.nodes if n.type == 'BSDF_PRINCIPLED')
fb.inputs['Roughness'].default_value = .52; fb.inputs['Specular IOR Level'].default_value = .40
fb.inputs['Subsurface Weight'].default_value = .12; fb.inputs['Subsurface Radius'].default_value = (.9, .4, .25)
scn.render.engine = 'CYCLES'; scn.cycles.samples = 1; scn.cycles.device = 'CPU'
bk = scn.render.bake; bk.use_selected_to_active = True; bk.cage_extrusion = .004; bk.max_ray_distance = .012; bk.margin = 6
bpy.ops.object.select_all(action='DESELECT'); high.select_set(True); arm.select_set(True); bpy.context.view_layer.objects.active = arm
for nm, kind in (("color", 'EMIT'), ("normal", 'NORMAL')):
    im = bpy.data.images.new("hand_"+nm, TEX, TEX, alpha=False, float_buffer=False)
    if kind == 'NORMAL': im.colorspace_settings.name = 'Non-Color'
    ti = fn_.nodes.new('ShaderNodeTexImage'); ti.image = im; fn_.nodes.active = ti
    L_((em if kind == 'EMIT' else bs).outputs[0], outn.inputs['Surface'])
    bpy.ops.object.bake(type=kind)
    im.filepath_raw = f"{OUT}/hand_{nm}.jpg"; im.file_format = 'JPEG'; im.save(quality=93)
    cs = im.colorspace_settings.name; im2 = bpy.data.images.load(f"{OUT}/hand_{nm}.jpg"); im2.colorspace_settings.name = cs; im2.pack(); ti.image = im2; bpy.data.images.remove(im)
    if kind == 'EMIT': fn_.links.new(ti.outputs[0], fb.inputs['Base Color'])
    else:
        nm_ = fn_.nodes.new('ShaderNodeNormalMap'); fn_.links.new(ti.outputs[0], nm_.inputs['Color']); fn_.links.new(nm_.outputs[0], fb.inputs['Normal'])
    log("baked", nm)
bpy.data.objects.remove(high)

# ---------- the left arm: the right one mirrored ----------
left = arm.copy(); left.data = arm.data.copy(); left.name = left.data.name = "ArmL"; scn.collection.objects.link(left)
left.data.transform(Matrix.Scale(-1, 4, (1, 0, 0))); left.data.flip_normals(); left.data.update()
PA = arr(arm, "co")
skin_to(arm, weights(PA), ".R"); skin_to(left, weights(PA), ".L")       # same vertex order, mirrored
log("rigged:", len(B), "bones")

# ---------- export ----------
bpy.ops.object.select_all(action='DESELECT')
for o in (arm, left, rig): o.select_set(True)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/fp_arms.glb", export_format='GLB', use_selection=True, export_tangents=True); log("glb")

# ---------- previews ----------
def light(loc, at, e, size, col=(1,1,1)):
    l = bpy.data.lights.new("L", 'AREA'); l.energy, l.size, l.color = e, size, col; o = bpy.data.objects.new("L", l); o.location = loc
    o.rotation_euler = (Vector(at)-Vector(loc)).to_track_quat('-Z', 'Y').to_euler(); scn.collection.objects.link(o); return o
w = bpy.data.worlds.new("W"); scn.world = w; w.use_nodes = True; next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND').inputs[0].default_value = (.02,.02,.024,1)
light((.4,.0,.5), (0,.3,0), 6, .3); light((-.5,.6,.3), (0,.3,0), 3, .4, (.8,.85,1)); light((.1,.9,-.3), (0,.3,0), 1.5, .3)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scn.collection.objects.link(cam); scn.camera = cam
r = scn.render; r.engine = 'BLENDER_EEVEE'; scn.eevee.taa_render_samples = 32; r.image_settings.file_format = 'PNG'
ONLY = os.environ.get("HANDS_SHOTS", "")
def shot(name, loc, at, lens=50, size=(1000, 800)):
    if ONLY and name not in ONLY.split(","): return
    cam.location = loc; cam.data.lens = lens; cam.rotation_euler = (Vector(at)-Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    r.resolution_x, r.resolution_y = size; r.filepath = f"{OUT}/preview-{name}.png"; bpy.ops.render.render(write_still=True); log(name)
left.hide_render = True                                    # the mirror shares the right arm's space; it would hide it
shot("back", (.30, .30, .22), (0, .30, 0)); shot("palm", (-.30, .32, .10), (0, .30, 0)); left.hide_render = False; left.location.x = -.16; arm.location.x = .16
shot("pair", (0, -.10, .32), (0, .28, 0), 35, (1200, 700))
left.location.x = arm.location.x = 0; left.hide_render = True
def rot(b, ang, axis='Z'):
    pb = rig.pose.bones[b]; pb.rotation_mode = 'XYZ'; setattr(pb.rotation_euler, 'xyz'[ 'XYZ'.index(axis)], ang)
for n in ("index", "middle", "ring", "pinky"):
    for i, a_ in zip((1, 2, 3), (1.2, 1.4, .8)): rot(f"{n}_{i}.R", a_)
bpy.context.view_layer.update(); shot("fist", (.28, .36, .18), (0, .31, 0))
for pb in rig.pose.bones: pb.rotation_euler = (0, 0, 0)
bpy.ops.wm.save_as_mainfile(filepath=f"{OUT}/fp_arms.blend"); log("done")
