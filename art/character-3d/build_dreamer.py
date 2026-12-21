"""Builds the dreamer (CR15): a young man in a grey polo, dark jeans and blue canvas sneakers.
Sculpted as one distance field, coloured by which part each point belongs to, rigged to the
joints src/house/person_body.gd animates. Previews, .blend and .glb.
Run: blender --background --factory-startup --python build_dreamer.py -- <output folder>
Units are metres. Z is up and he faces -Y (+Z in Godot). The face is a generic one."""
import bpy, sys, os, math, time
import numpy as np
import openvdb as vdb
from mathutils import Vector, Matrix

OUT = sys.argv[sys.argv.index("--") + 1]
os.makedirs(OUT, exist_ok=True)
T0 = time.time()
def log(*a): print(f"[{time.time()-T0:6.1f}s]", *a, flush=True)
V = lambda *a: np.array(a, dtype=float)
unit = lambda v: v / np.linalg.norm(v)
step = lambda a, b, v: (lambda t: t*t*(3-2*t))(np.clip((v-a)/(b-a), 0, 1))

VOX, BAND, TRIS = 0.0025, 0.03, 26000
if os.environ.get("DREAMER_QUICK"): VOX = 0.004
LO, HI = V(-.34, -.24, -.02), V(.34, .18, 1.82)
SHAPE = tuple(np.ceil((HI - LO) / VOX).astype(int))
# Two fields: the body, and the arms (kept apart so a hand never fuses to a hip).
GRIDS = {"body": np.full(SHAPE, BAND, np.float32), "arms": np.full(SHAPE, BAND, np.float32)}
CUR = "body"

# Joints, matching PersonBody (Godot y up -> Blender z up, Godot +z forward -> Blender -y).
HIP, TORSO, NECK, SHOULDER, UPPER, FORE, THIGH, SHIN = .92, .55, .08, .20, .27, .25, .42, .40
CHEST = HIP + TORSO                    # 1.47
J = {"hips": V(0, 0, HIP), "chest": V(0, 0, CHEST), "neck": V(0, 0, CHEST + .02), "head": V(0, 0, CHEST + .02 + NECK)}
for s, e in ((1, "L"), (-1, "R")):
    J["leg" + e] = V(s * .09, 0, HIP - .02); J["knee" + e] = J["leg" + e] - V(0, 0, THIGH); J["ankle" + e] = J["knee" + e] - V(0, 0, SHIN)
    J["arm" + e] = J["chest"] + V(s * SHOULDER, 0, -.02); J["elbow" + e] = J["arm" + e] - V(0, 0, UPPER); J["wrist" + e] = J["elbow" + e] - V(0, 0, FORE)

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
PARTS = []                                                 # (label, fn, lo, hi): to colour by
def add(label, lo, hi, fn, k, cut=False):
    m = BAND + .01
    sl, x, y, z = region(np.asarray(lo) - m, np.asarray(hi) + m)
    d = fn(x, y, z); F = GRIDS[CUR]
    F[sl] = -smin(-F[sl], d, k) if cut else smin(F[sl], d, k)
    if not cut and label: PARTS.append((label, fn, np.asarray(lo) - .02, np.asarray(hi) + .02, CUR))
def cone_d(x, y, z, p, q, r1, r2):
    a = q - p; L = max(a @ a, 1e-9)
    t = np.clip(((x-p[0])*a[0] + (y-p[1])*a[1] + (z-p[2])*a[2]) / L, 0, 1)
    return np.sqrt((x-p[0]-t*a[0])**2 + (y-p[1]-t*a[1])**2 + (z-p[2]-t*a[2])**2) - (r1 + (r2-r1)*t)
def cone(label, p, q, r1, r2, k=.01, cut=False):
    r = max(r1, r2); add(label, np.minimum(p, q)-r, np.maximum(p, q)+r, lambda x, y, z: cone_d(x, y, z, p, q, r1, r2), k, cut)
def ell_d(x, y, z, c, r):
    k0 = np.sqrt(((x-c[0])/r[0])**2 + ((y-c[1])/r[1])**2 + ((z-c[2])/r[2])**2)
    k1 = np.sqrt(((x-c[0])/r[0]**2)**2 + ((y-c[1])/r[1]**2)**2 + ((z-c[2])/r[2]**2)**2)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
def ell(label, c, r, k=.02, cut=False): c, r = V(*c), V(*r); add(label, c-r, c+r, lambda x, y, z: ell_d(x, y, z, c, r), k, cut)
def rbox_d(x, y, z, c, h, r):
    q = [np.abs(x-c[0])-h[0], np.abs(y-c[1])-h[1], np.abs(z-c[2])-h[2]]
    out = np.sqrt(sum(np.maximum(v, 0)**2 for v in q)); inside = np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]), 0)
    return out + inside - r
def rbox(label, c, h, r, k=.01, cut=False): c, h = V(*c), V(*h); add(label, c-h-r, c+h+r, lambda x, y, z: rbox_d(x, y, z, c, h, r), k, cut)
def tube(label, pts, radii, k=.01):
    pts = [V(*p) for p in pts]
    for a, b, r1, r2 in zip(pts[:-1], pts[1:], radii[:-1], radii[1:]): cone(label, a, b, r1, r2, k)

# ---------- body ----------
# The torso, lofted through cross-sections: (height, half width, half depth, centre forward/back).
LOFT = np.array([(.86, .158, .102, .005), (.93, .156, .100, .0), (1.02, .142, .094, .0), (1.10, .140, .094, -.004),
                 (1.20, .150, .102, -.004), (1.30, .163, .108, .0), (1.37, .168, .104, .006), (1.42, .158, .090, .01),
                 (1.455, .125, .072, .012), (1.475, .07, .058, .012)])
def torso_d(x, y, z):
    a = np.interp(z, LOFT[:, 0], LOFT[:, 1]); b = np.interp(z, LOFT[:, 0], LOFT[:, 2]); cy = np.interp(z, LOFT[:, 0], LOFT[:, 3])
    side = (np.sqrt((x/a)**2 + ((y-cy)/b)**2) - 1.0) * np.minimum(a, b)
    return np.maximum(side, np.maximum(LOFT[0, 0] - z, z - LOFT[-1, 0]))
add("shirt", V(-.2, -.13, .84), V(.2, .13, 1.49), torso_d, .01)
for s in (1, -1):
    ell("shirt", (s*.182, .0, 1.428), (.046, .052, .045), .02)            # shoulder cap
    cone("shirt", V(s*.05, .014, 1.47), V(s*.17, .0, 1.44), .05, .036, .03)   # trapezius under the shirt
    ell("shirt", (s*.075, -.08, 1.335), (.06, .03, .05), .03)             # chest under the shirt
cone("shirt", V(0, .0, .925), V(0, .0, .915), .162, .164, .006)           # the hem over the jeans
# Collar, placket and buttons, the chest pocket on his left.
def collar_d(x, y, z):
    c = V(0, .012, 1.478); n = unit(V(0, .3, 1))
    h = (x-c[0])*n[0] + (y-c[1])*n[1] + (z-c[2])*n[2]; d2 = (x-c[0])**2 + (y-c[1])**2 + (z-c[2])**2
    return np.sqrt((np.sqrt(np.maximum(d2 - h*h, 0)) - .062)**2 + (h*.7)**2) - .009
add("collar", V(-.09, -.08, 1.45), V(.09, .1, 1.51), collar_d, .004)
rbox("collar", (0, -.101, 1.418), (.012, .003, .04), .002, .003)          # placket
for i in range(3): ell("button", (0, -.106, 1.445 - i*.026), (.0055, .003, .0055), .001)
rbox("pocket", (.072, -.111, 1.335), (.038, .003, .042), .002, .003)
# Neck and head: a generic face.
cone("skin", V(0, .014, 1.45), V(0, .008, 1.625), .058, .05, .02)
ell("skin", (0, .012, 1.70), (.077, .096, .088), .02)                     # cranium
ell("skin", (0, -.03, 1.655), (.066, .07, .084), .025)                    # face
ell("skin", (0, -.035, 1.603), (.057, .058, .04), .02)                    # jaw
ell("skin", (0, -.068, 1.585), (.024, .02, .022), .012)                   # chin
tube("skin", [(-.042, -.082, 1.700), (0, -.089, 1.704), (.042, -.082, 1.700)], [.008, .009, .008], .012)   # brow
cone("skin", V(0, -.088, 1.692), V(0, -.099, 1.655), .007, .011, .008)  # nose bridge
ell("skin", (0, -.102, 1.648), (.012, .011, .011), .006)                  # nose tip
for s in (1, -1):
    ell("skin", (s*.013, -.094, 1.645), (.009, .008, .007), .005)        # nostril wings
    ell("skin", (s*.047, -.064, 1.664), (.022, .016, .014), .015)        # cheekbone
    ell("skin", (s*.079, .006, 1.672), (.010, .019, .027), .006)         # ear
    ell("", (s*.031, -.088, 1.683), (.015, .01, .0085), .006, cut=True)  # eye socket
    ell("eye", (s*.031, -.077, 1.683), (.0105, .0105, .0105), .001)
    ell("iris", (s*.031, -.0873, 1.6832), (.0062, .0014, .0062), .0005)
    tube("skin", [(s*.019, -.086, 1.688), (s*.031, -.0895, 1.6905), (s*.043, -.085, 1.688)], [.003, .0035, .003], .004)   # upper lid
ell("lips", (0, -.089, 1.623), (.021, .008, .0058), .004)
ell("lips", (0, -.087, 1.611), (.019, .008, .0065), .004)
# Arms: short polo sleeves, bare forearms, hands hanging relaxed. Their own field.
CUR = "arms"
for s, e in ((1, "L"), (-1, "R")):
    sh, el, wr = J["arm"+e], J["elbow"+e], J["wrist"+e]
    cone("skin", sh, el, .044, .036, .012)
    cone("sleeve", sh + V(0, 0, .01), sh - V(0, 0, .135), .05, .049, .01)
    cone("skin", el, wr, .036, .028, .01)
    ell("skin", tuple(el + V(0, .014, 0)), (.028, .026, .028), .015)
    palm = wr - V(0, 0, .052)
    rbox("skin", tuple(palm + V(0, -.004, 0)), (.012, .036, .04), .011, .012)
    for n, (dy, L) in enumerate(((-.026, .082), (-.009, .092), (.008, .088), (.024, .07))):
        b = wr + V(s*.002, dy, -.09)
        tube("skin", [b, b + V(-s*.003, -.004, -L*.55), b + V(-s*.006, -.010, -L)], [.009, .008, .007], .005)
    thumb = wr + V(-s*.006, -.034, -.03)
    tube("skin", [thumb, thumb + V(-s*.006, -.018, -.033), thumb + V(-s*.004, -.027, -.056)], [.0105, .009, .008], .007)
CUR = "body"
# Legs in straight-leg jeans, sitting on the shoes.
for s, e in ((1, "L"), (-1, "R")):
    hp, kn, an = J["leg"+e], J["knee"+e], J["ankle"+e]
    cone("jeans", hp + V(0, .0, .03), kn, .088, .063, .015)
    ell("jeans", tuple(kn + V(0, -.012, .0)), (.06, .058, .05), .02)
    cone("jeans", kn, an + V(0, .006, -.02), .062, .058, .01)
    ell("jeans", (s*.072, .04, .92), (.075, .062, .07), .025)             # seat
    # Low-top canvas sneakers: white rubber sole and toe cap, blue canvas, white laces.
    fx = s * .095
    rbox("sole", (fx, -.035, .013), (.042, .13, .011), .012, .005)
    ell("toecap", (fx, -.148, .03), (.043, .034, .027), .006)
    ell("shoe", (fx, -.055, .05), (.046, .112, .046), .015)
    ell("shoe", (fx, .048, .06), (.043, .048, .05), .015)                 # heel counter
    cone("shoe", an + V(0, .0, -.02), an + V(0, -.02, -.055), .038, .044, .015)
    for i in range(4): cone("lace", V(fx-.018, -.055-.02*i, .087-.006*i), V(fx+.018, -.055-.02*i, .087-.006*i), .0035, .0035, .002)
log("body")

# ---------- mesh ----------
bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene
def activate(o):
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
def mesh_of(name, F, tris):
    g = vdb.FloatGrid(BAND); g.copyFromArray(F); g.transform = vdb.createLinearTransform(VOX)
    pts, tri, quads = g.convertToPolygons(isovalue=0., adaptivity=0.)
    pts = pts.astype(float) + LO
    if len(tri): quads = np.vstack([quads, np.column_stack([tri, tri[:, 2]])])
    a, b, c = pts[quads[:, 0]], pts[quads[:, 1]], pts[quads[:, 2]]
    if np.einsum('ij,ij->i', a, np.cross(b, c)).sum() < 0: quads = quads[:, ::-1]
    me = bpy.data.meshes.new(name); me.from_pydata(pts.tolist(), [], [list(dict.fromkeys(q)) for q in quads.tolist()]); me.validate()
    o = bpy.data.objects.new(name, me); scn.collection.objects.link(o); activate(o)
    md = o.modifiers.new("d", 'DECIMATE'); md.ratio = min(1.0, tris / (2*len(quads))); md.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="d"); return o
body = mesh_of("Dreamer", GRIDS["body"], TRIS * .72)
arms = mesh_of("Arms", GRIDS["arms"], TRIS * .28)
src = arms.data.attributes.new("from_arms", 'FLOAT', 'POINT'); src.data.foreach_set("value", np.ones(len(arms.data.vertices), np.float32))
bpy.ops.object.select_all(action='DESELECT'); arms.select_set(True); body.select_set(True); bpy.context.view_layer.objects.active = body
bpy.ops.object.join(); bpy.ops.object.shade_smooth()
log("game mesh:", len(body.data.polygons), "triangles")

# ---------- colour: whichever part is nearest, with a little cloth and skin texture ----------
P = np.empty(len(body.data.vertices)*3); body.data.vertices.foreach_get("co", P); P = P.reshape(-1, 3)
x, y, z = P.T
best = np.full(len(P), 9.0); label = np.array(["skin"] * len(P), dtype=object)
from_arms = np.zeros(len(P), np.float32); body.data.attributes["from_arms"].data.foreach_get("value", from_arms); from_arms = from_arms > .5
for name, fn, lo, hi, grid in PARTS:
    inside = np.all((P >= lo) & (P <= hi), axis=1) & (from_arms == (grid == "arms")); idx = np.nonzero(inside)[0]
    if not len(idx): continue
    d = fn(x[idx], y[idx], z[idx]); better = d < best[idx]
    best[idx[better]] = d[better]; label[idx[better]] = name
rng = np.random.default_rng(15)
noise = lambda f: .5 + .25*np.sin(f*x*37 + 3*np.sin(z*23)) * np.sin(f*y*41 + z*29) + .25*np.sin(f*z*53 + x*17)
srgb = lambda *c: np.array(c) ** 2.2                       # colours are picked as seen, stored linear
SKIN, HAIR = srgb(.47, .31, .22), srgb(.07, .055, .05)
col = {
    "skin": SKIN, "shirt": srgb(.42, .43, .45), "sleeve": srgb(.42, .43, .45), "collar": srgb(.39, .40, .42), "pocket": srgb(.40, .41, .43),
    "button": srgb(.72, .72, .70), "jeans": srgb(.16, .20, .27), "shoe": srgb(.36, .44, .64), "sole": srgb(.90, .90, .87),
    "toecap": srgb(.88, .88, .85), "lace": srgb(.94, .94, .92), "lips": srgb(.40, .25, .19), "eye": srgb(.74, .70, .64), "iris": srgb(.08, .055, .04),
}
C = np.array([col[n] for n in label])
# Below the hem the torso is jeans.
low = (label == "shirt") & (z < .912); label[low] = "jeans"; C[low] = col["jeans"]
cloth = np.isin(label, ["shirt", "sleeve", "collar", "pocket"])
C[cloth] *= (.88 + .2 * noise(3.0)[cloth])[:, None]                          # heather grey
denim = label == "jeans"
fade = np.clip(.5 + .5*np.sin(z*9.0 + 1.2), 0, 1) * (y < 0)                 # lighter where the knees and thighs wear
C[denim] *= (.9 + .25 * noise(2.0)[denim] + .25 * fade[denim])[:, None]
skin = label == "skin"
C[skin] *= (.92 + .12 * noise(1.5)[skin])[:, None]
# Short hair (a fade): a smooth hairline round the head; a short goatee and moustache.
hc = V(0, .012, 1.66)
phi = np.abs(np.arctan2(x - hc[0], -(y - hc[1])))
hairline = np.interp(phi, [0, .55, 1.1, 1.45, 1.8, 2.4, math.pi], [1.737, 1.731, 1.712, 1.695, 1.672, 1.625, 1.605])
on_head = skin & (z > 1.58) & (np.sqrt((x-hc[0])**2 + (y-hc[1])**2 + (z-1.68)**2) < .125)
ears = skin & (np.abs(x) > .07) & (np.abs(y - .006) < .03) & (z > 1.64) & (z < 1.70)
h = step(-.004, .006, z - hairline) * on_head * ~ears
side = np.clip((phi - .9) / .9, 0, 1)                                   # shorter at the sides: the fade
h *= .75 + .25 * (1 - side) * step(1.69, 1.73, z)
gx = np.abs(x)
goatee = skin & (y < -.06) & (gx < .026) & (z > 1.566) & (z < 1.604)
stache = skin & (y < -.08) & (gx < .028) & (z > 1.627) & (z < 1.636)
C = C * (1 - h[:, None]) + HAIR * h[:, None]
C[goatee | stache] = HAIR * 1.3
at = body.data.color_attributes.new("Col", 'FLOAT_COLOR', 'POINT')
C4 = np.ones((len(P), 4), np.float32); C4[:, :3] = np.clip(C, 0, 1); at.data.foreach_set("color", C4.ravel())
mat = bpy.data.materials.new("Dreamer"); mat.use_nodes = True; nt = mat.node_tree; p = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
vc = nt.nodes.new('ShaderNodeVertexColor'); vc.layer_name = "Col"; nt.links.new(vc.outputs['Color'], p.inputs['Base Color'])
p.inputs['Roughness'].default_value = .8; p.inputs['Specular IOR Level'].default_value = .25
body.data.materials.append(mat)
log("coloured:", {n: int((label == n).sum()) for n in col})

# ---------- skeleton: one bone per PersonBody joint ----------
B = [("hips", None, V(0, 0, HIP), V(0, 0, 1.0)), ("spine", "hips", V(0, 0, 1.0), V(0, 0, 1.28)), ("chest", "spine", V(0, 0, 1.28), J["neck"]),
     ("neck", "chest", J["neck"], J["head"]), ("head", "neck", J["head"], J["head"] + V(0, 0, .2))]
for e in ("L", "R"):
    B += [("thigh."+e, "hips", J["leg"+e], J["knee"+e]), ("shin."+e, "thigh."+e, J["knee"+e], J["ankle"+e]),
          ("foot."+e, "shin."+e, J["ankle"+e], J["ankle"+e] + V(0, -.14, -.06)),
          ("upper_arm."+e, "chest", J["arm"+e], J["elbow"+e]), ("forearm."+e, "upper_arm."+e, J["elbow"+e], J["wrist"+e]),
          ("hand."+e, "forearm."+e, J["wrist"+e], J["wrist"+e] - V(0, 0, .17))]
ad = bpy.data.armatures.new("DreamerRig"); rig = bpy.data.objects.new("DreamerRig", ad); scn.collection.objects.link(rig); activate(rig)
bpy.ops.object.mode_set(mode='EDIT')
for n, par, h, t in B:
    bn = ad.edit_bones.new(n); bn.head, bn.tail = h, t
    if par: bn.parent = ad.edit_bones[par]
bpy.ops.object.mode_set(mode='OBJECT')
names = [b[0] for b in B]
D = np.stack([cone_d(x, y, z, h, t, 0, 0) for n, _, h, t in B], 1)
# Arms belong to the arms only out past the shoulder; the torso never follows a lifted arm.
for i, (n, *_r) in enumerate(B):
    if n.startswith(("upper_arm", "forearm", "hand")): D[:, i] += .3 * step(.178, .155, np.abs(x)) * step(1.47, 1.40, z)
    if n.startswith("thigh"): D[:, i] += .2 * step(.95, 1.0, z)
# Each part may only follow the bones it belongs to: jeans never go with a hand.
legs = ("hips", "spine", "thigh", "shin", "foot")
trunk = ("hips", "spine", "chest", "neck", "upper_arm")
arm = ("chest", "upper_arm", "forearm", "hand")
headish = ("neck", "head", "chest")
lab = label.copy()
for i, n in enumerate(names):
    ok = np.zeros(len(P), bool)
    ok |= np.isin(lab, ["jeans", "shoe", "sole", "toecap", "lace"]) & n.startswith(legs)
    ok |= np.isin(lab, ["shirt", "collar", "pocket", "button"]) & n.startswith(trunk) & ((not n.startswith("upper_arm")) | (z > 1.36))
    ok |= (lab == "sleeve") & n.startswith(arm)
    ok |= np.isin(lab, ["eye", "iris", "lips"]) & (n == "head")
    is_head = (lab == "skin") & ~from_arms
    ok |= is_head & n.startswith(headish)
    ok |= (lab == "skin") & ~is_head & n.startswith(arm)
    D[~ok, i] = 9.0
soft = np.where((z < .12) | (np.abs(x) > .17) & (z < 1.0), .008, .02)
W = np.exp(-(D - D.min(1, keepdims=True)) / soft[:, None])
W[:, names.index("head")] += 40 * step(1.585, 1.61, z) * (np.abs(x) < .12)
drop = np.argsort(W, 1)[:, :-4]; np.put_along_axis(W, drop, 0, 1); W /= W.sum(1, keepdims=True)
for i, n in enumerate(names):
    vg = body.vertex_groups.new(name=n)
    for v in np.nonzero(W[:, i] > .004)[0]: vg.add([int(v)], float(W[v, i]), 'REPLACE')
body.parent = rig; body.modifiers.new("Armature", 'ARMATURE').object = rig
log("rigged:", len(B), "bones")

bpy.ops.object.select_all(action='DESELECT'); body.select_set(True); rig.select_set(True)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/dreamer.glb", export_format='GLB', use_selection=True); log("glb")

# ---------- previews ----------
def light(loc, at, e, size, c=(1, 1, 1)):
    l = bpy.data.lights.new("L", 'AREA'); l.energy, l.size, l.color = e, size, c; o = bpy.data.objects.new("L", l); o.location = loc
    o.rotation_euler = (Vector(at)-Vector(loc)).to_track_quat('-Z', 'Y').to_euler(); scn.collection.objects.link(o)
w = bpy.data.worlds.new("W"); scn.world = w; w.use_nodes = True; next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND').inputs[0].default_value = (.5, .5, .52, 1)
light((-1.6, -2.4, 2.6), (0, 0, 1.0), 260, 1.2); light((2.0, 1.8, 2.2), (0, 0, 1.0), 160, 1.5, (.85, .9, 1)); light((2.2, -2.0, 1.0), (0, 0, 1.0), 70, 2.0)
fl = bpy.data.meshes.new("Floor"); fl.from_pydata([(-20, -20, 0), (20, -20, 0), (20, 20, 0), (-20, 20, 0)], [], [(0, 1, 2, 3)]); fo = bpy.data.objects.new("Floor", fl); scn.collection.objects.link(fo)
fm = bpy.data.materials.new("F"); fm.use_nodes = True; next(n for n in fm.node_tree.nodes if n.type == 'BSDF_PRINCIPLED').inputs['Base Color'].default_value = (.6, .6, .62, 1); fl.materials.append(fm)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scn.collection.objects.link(cam); scn.camera = cam
r = scn.render; r.engine = 'BLENDER_EEVEE'; scn.eevee.taa_render_samples = 32; r.image_settings.file_format = 'PNG'
def shot(name, az, at, dist, size, lens=70):
    a = math.radians(az); cam.location = Vector((math.sin(a)*dist + at[0], -math.cos(a)*dist + at[1], at[2])); cam.data.lens = lens
    cam.rotation_euler = (Vector(at)-cam.location).to_track_quat('-Z', 'Y').to_euler(); r.resolution_x, r.resolution_y = size; r.filepath = f"{OUT}/preview-{name}.png"; bpy.ops.render.render(write_still=True); log(name)
for n, a in (("front", 0), ("side", 90), ("back", 180), ("34", 35)): shot(n, a, (0, 0, .9), 5.0, (560, 1000))
shot("face", 15, (0, -.02, 1.66), 1.0, (800, 800)); shot("feet", 30, (0, -.04, .08), 1.1, (900, 600))
def rot(bn, xr=0, yr=0, zr=0):
    pb = rig.pose.bones[bn]; m = pb.bone.matrix_local.to_3x3(); R = Matrix.Rotation(math.radians(zr), 3, 'Z') @ Matrix.Rotation(math.radians(yr), 3, 'Y') @ Matrix.Rotation(math.radians(xr), 3, 'X')
    pb.rotation_mode = 'QUATERNION'; pb.rotation_quaternion = (m.inverted() @ R @ m).to_quaternion()
rot("thigh.L", xr=-30); rot("shin.L", xr=40); rot("thigh.R", xr=20); rot("shin.R", xr=10); rot("upper_arm.L", xr=25); rot("upper_arm.R", xr=-30); rot("forearm.R", xr=-40); rot("forearm.L", xr=-15)
bpy.context.view_layer.update(); shot("walk", 60, (0, 0, .9), 5.0, (700, 1000))
for pb in rig.pose.bones: pb.rotation_quaternion = (1, 0, 0, 0)
bpy.ops.wm.save_as_mainfile(filepath=f"{OUT}/dreamer.blend"); log("done")
