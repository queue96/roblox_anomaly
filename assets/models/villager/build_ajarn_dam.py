# Build special elder walk-in NPC "อาจารย์ดำกีต้าผี" (villager_ajarn_dam)
# Run headless:
#   C:\tools\blender\blender.exe -b --factory-startup --python assets/models/villager/build_ajarn_dam.py
#
# Non-destructive: reads villager_male.blend, NEVER overwrites it.
# Outputs:
#   assets/models/villager/textures/m_ajarndam_upper_{Color,Normal,Roughness}.png
#   assets/models/villager/textures/m_ajarndam_lower_{Color,Normal,Roughness}.png
#   assets/models/villager/textures/ajarndam_glasses_{Color,Roughness,Metallic}.png
#   assets/models/villager/upload_ajarn_dam/villager_ajarn_dam.fbx (+ copied PNG textures)
#   assets/models/villager/design/ajarn_dam_preview.png (and copy to artifact dir if passed via --preview)
import bpy, bmesh, os, sys, math, re, shutil, time, traceback
import numpy as np
from mathutils import Vector, Matrix, noise

HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = os.path.dirname(HERE)
OLD = os.path.join(MODELS, "human_base")
TEX = os.path.join(HERE, "textures")
UP = os.path.join(HERE, "upload_ajarn_dam")
OUT = os.path.join(HERE, "design")
os.makedirs(TEX, exist_ok=True)
os.makedirs(UP, exist_ok=True)
os.makedirs(OUT, exist_ok=True)

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
EXTRA_PREVIEW = argv[argv.index("--preview") + 1] if "--preview" in argv else None

SC = 1.0
RES = 1024
STUDS_PER_M = 3.5
SKIN_BASE = (0.90, 0.73, 0.61)
PREVIEW_TINT = (0.84, 0.72, 0.62)  # warm elder Thai skin tone for preview

log = []
def L(*a):
    s = " ".join(str(x) for x in a)
    log.append(s)
    print(s)

def load_ns(path, extra=None):
    ns = {"__name__": "lib", "__file__": path}
    if extra:
        ns.update(extra)
    src = open(path, encoding="utf-8").read().replace(
        "col = mix(col, skin*0.35 if not ghost",
        "pass # no nostril dots: col = mix(col, skin*0.35 if not ghost",
    )
    exec(compile(src, path, "exec"), ns)
    ns["M"] = MODELS
    return ns

# ---------------------------------------------------------------- helpers (from paint.py)
class ObjFrame:
    def __init__(self, ob, fr):
        me = ob.data
        mw = ob.matrix_world
        self.gi = {g.name: g.index for g in ob.vertex_groups}
        self.joints = fr.joints
        self.w = np.zeros((len(me.vertices), len(ob.vertex_groups)), np.float32)
        for v in me.vertices:
            for g in v.groups:
                self.w[v.index, g.group] = g.weight
        self.co = np.array([tuple(mw @ v.co) for v in me.vertices])
        self.nrm = np.array([tuple((mw.to_3x3() @ v.normal).normalized()) for v in me.vertices])

def faces_of(me, k):
    a = me.attributes["part"].data
    return [p.index for p in me.polygons if a[p.index].value == k]

def get_uv_array(me):
    lay = me.uv_layers.active.data
    uv = np.zeros((len(me.loops), 2), np.float64)
    for i, d in enumerate(lay):
        uv[i] = (d.uv[0], d.uv[1])
    return uv

def rasterise(body, fr, uv, faces):
    me = body.data
    me.calc_loop_triangles()
    dom = fr.w.argmax(1)
    fs = set(faces)
    n = RES
    P = np.zeros((n, n, 3))
    Nn = np.zeros((n, n, 3))
    ppm = np.zeros((n, n))
    bone = np.full((n, n), -1, np.int32)
    fidx = np.full((n, n), -1, np.int32)
    for t in me.loop_triangles:
        if t.polygon_index not in fs:
            continue
        V = list(t.vertices)
        q = np.array([uv[l] for l in t.loops]) * n - 0.5
        x0, y0 = np.floor(q.min(0)).astype(int)
        x1, y1 = np.ceil(q.max(0)).astype(int)
        x0, y0 = max(x0, 0), max(y0, 0)
        x1, y1 = min(x1, n - 1), min(y1, n - 1)
        if x1 < x0 or y1 < y0:
            continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        (ax, ay), (bx, by), (cx, cy) = q
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(den) < 1e-12:
            continue
        l0 = ((by - cy) * (X - cx) + (cx - bx) * (Y - cy)) / den
        l1 = ((cy - ay) * (X - cx) + (ax - cx) * (Y - cy)) / den
        l2 = 1 - l0 - l1
        ins = (l0 >= -0.02) & (l1 >= -0.02) & (l2 >= -0.02)
        if not ins.any():
            continue
        p3 = fr.co[V]
        n3 = fr.nrm[V]
        lam = np.stack([l0, l1, l2], -1)[ins]
        yy, xx = Y[ins], X[ins]
        P[yy, xx] = lam @ p3
        Nn[yy, xx] = lam @ n3
        a3 = np.linalg.norm(np.cross(p3[1] - p3[0], p3[2] - p3[0])) / 2
        ppm[yy, xx] = math.sqrt((abs(den) / 2) / max(a3, 1e-12))
        bone[yy, xx] = dom[np.array(V)[lam.argmax(1)]]
        fidx[yy, xx] = t.polygon_index
    Nn /= np.maximum(np.linalg.norm(Nn, axis=-1, keepdims=True), 1e-9)
    return dict(P=P, N=Nn, ppm=ppm, bone=bone, mask=bone >= 0, fr=fr, names=list(fr.gi.keys()), face=fidx)

def face_landmarks(fr):
    dz = 0.012
    nose = [(0, -0.097, 1.703), (0, -0.108, 1.668), (0, -0.116, 1.648), (0, -0.104, 1.636), (0, -0.090, 1.660)]
    for sx in (1, -1):
        nose += [(0.012 * sx, -0.099, 1.668), (0.018 * sx, -0.098, 1.640)]
    nose = np.array([(x * SC, y * SC, (z - dz) * SC) for x, y, z in nose])
    naz, nh, nfw = fr.local(nose)
    top_h, base_h = float(nh.max()), float(nh.min())
    tip_h = float(nh[np.argmax(nfw)])
    az, h, fw = fr.local(fr.co)
    hw = fr.w[:, fr.gi["head"]] > 0.99
    front = hw & (np.abs(az) < math.radians(12))
    RF = float(np.median(fw[front & (np.abs(h - (top_h + tip_h) / 2) < 0.03 * fr.s)]))
    chin_h = float(h[front].min())
    return dict(
        h0=float(h[hw].min()), h1=float(h[hw].max()), s=fr.s, RF=RF,
        top_h=top_h, tip_h=tip_h, base_h=base_h, chin_h=chin_h,
        eye_h=top_h - 0.22 * (top_h - tip_h),
        mouth_h=base_h - 0.40 * (base_h - chin_h),
        wing_x=float(np.abs(naz).max() * RF),
    )

def save_rgba(rgb, a, path):
    img = bpy.data.images.new("_s", rgb.shape[1], rgb.shape[0], alpha=True)
    px = np.concatenate([np.clip(rgb, 0, 1), np.clip(a, 0, 1)[..., None]], -1).astype(np.float32)
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = path
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)

def tinted(rgb, a, tint):
    return rgb * (1 - a[..., None] + a[..., None] * np.array(tint))

# ---------------------------------------------------------------- plaid flannel shirt painter
def tartan_pattern(u, v):
    """Bold red/black/white plaid flannel pattern matching reference photo.
    u, v in metres (repeating tartan cell ~0.135 m for bold readable flannel checks)."""
    cell = 0.135
    pu = (u / cell) % 1.0
    pv = (v / cell) % 1.0

    # Symmetric tartan band profile along one axis:
    #   center 0.50: dark charcoal/black bold band (width ~0.22) with thin crisp white twin stripes inside
    #   edges 0.00/1.00: vibrant crimson red field with soft white/cream accent stripe
    def axis_bands(p):
        d_blk = np.abs(p - 0.50)
        blk = np.clip(1.0 - (d_blk - 0.095) / 0.025, 0.0, 1.0)
        # crisp white accent stripe near edge of black band (at 0.34 and 0.66)
        w1 = np.exp(-((np.abs(p - 0.50) - 0.165) / 0.028) ** 2)
        # thin dark shadow line at 0.00 / 1.00
        d0 = np.minimum(p, 1.0 - p)
        thin_blk = np.clip(1.0 - (d0 - 0.022) / 0.014, 0.0, 1.0)
        # subtle white pin-stripe at 0.08 / 0.92
        w2 = np.exp(-((d0 - 0.075) / 0.016) ** 2) * 0.55
        return blk, thin_blk, np.clip(w1 + w2, 0.0, 1.0)

    bu, tbu, wu = axis_bands(pu)
    bv, tbv, wv = axis_bands(pv)

    red = np.array((0.76, 0.12, 0.10))
    dark_red = np.array((0.36, 0.06, 0.06))
    black = np.array((0.06, 0.06, 0.07))
    white = np.array((0.91, 0.89, 0.86))
    soft_grey = np.array((0.44, 0.43, 0.44))

    # Start with vibrant crimson flannel base
    c = np.broadcast_to(red, u.shape + (3,)).copy()
    # Weave warp (u) and weft (v) threads (50/50 blend where bands cross!)
    # White stripes
    w_single = np.clip((wu + wv) * 0.55, 0.0, 1.0)
    w_cross = wu * wv
    c = c * (1 - w_single[..., None]) + white * w_single[..., None]
    c = c * (1 - w_cross[..., None] * 0.6) + white * (w_cross[..., None] * 0.6)
    # Dark bands: single band over red -> deep dark burgundy/charcoal; double cross -> solid charcoal black
    b_u = np.clip(bu + tbu * 0.75, 0.0, 1.0)
    b_v = np.clip(bv + tbv * 0.75, 0.0, 1.0)
    b_any = np.clip((b_u + b_v) * 0.55, 0.0, 1.0)
    b_cross = b_u * b_v
    # Where black crosses white -> medium cool grey
    c = c * (1 - b_any[..., None]) + np.where((wu + wv)[..., None] > 0.45, soft_grey, dark_red) * b_any[..., None]
    c = c * (1 - b_cross[..., None] * 0.88) + black * (b_cross[..., None] * 0.88)
    # Subtle twill flannel diagonal weave micro-contrast
    twill = 0.5 + 0.5 * np.sin((u + v) * 950.0)
    c = c * (0.94 + 0.10 * twill)[..., None]
    return np.clip(c, 0.0, 1.0)

def paint_ajarn_upper(sk, ras, col, hgt, rough, alpha):
    P, Nn = ras["P"], ras["N"]
    bn = np.array(ras["names"] + ["-"])[ras["bone"]]
    fr = ras["fr"]
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    m = ras["mask"]

    hand = np.array([b.startswith(("hand", "index", "middle", "ring", "pinky", "thumb")) for b in bn.ravel()]).reshape(bn.shape)
    arm = np.array([b.startswith(("upper_arm", "forearm")) for b in bn.ravel()]).reshape(bn.shape)
    shirt = m & ~hand

    # Full long sleeves down to wrists (sleeve = 0.96)
    sleeve_len = 0.96
    cuff_mask = np.zeros(m.shape, bool)
    arm_u = np.zeros(m.shape)
    arm_v = np.zeros(m.shape)
    for side, sx in (("L", 1), ("R", -1)):
        S = fr.joints["upper_arm." + side][0]
        W = fr.joints["hand." + side][0]
        d = W - S
        L_arm = float(np.linalg.norm(d))
        d_hat = d / max(L_arm, 1e-6)
        ta = ((P - S) @ d) / float(d @ d)
        this = arm & (np.sign(x) == sx)
        shirt &= ~(this & (ta > sleeve_len))
        cuff_mask |= this & (ta > sleeve_len - 0.085) & (ta <= sleeve_len)
        # Cylindrical coordinates along arm for clean plaid wrapping around sleeves
        perp = (P - S) - ((P - S) @ d_hat)[..., None] * d_hat
        ref_f = np.array((0.0, -1.0, 0.0))
        ref_f = ref_f - np.dot(ref_f, d_hat) * d_hat
        ref_f /= max(np.linalg.norm(ref_f), 1e-6)
        ref_r = np.cross(d_hat, ref_f)
        ang = np.arctan2(perp @ ref_r, perp @ ref_f)
        arm_u = np.where(this, ang * 0.055, arm_u)
        arm_v = np.where(this, ta * L_arm, arm_v)

    # Torso cylindrical coords (u wraps around chest/back, v = z)
    torso_ang = np.arctan2(x, -y)
    torso_u = torso_ang * 0.165
    torso_v = z - 1.05
    u_tex = np.where(arm, arm_u, torso_u)
    v_tex = np.where(arm, arm_v, torso_v)

    # Closed buttoned collar up to neck base
    zn = 1.515 * SC
    front = (y < 0)
    # Very shallow V only at the very top of neck above collar
    opening = shirt & front & (z > zn - 0.008 * SC) & (np.abs(x) < 0.045 * SC) & ~arm
    shirt &= ~opening

    # Compute tartan plaid color + soft flannel FBM tonal variation
    plaid = tartan_pattern(u_tex, v_tex)
    grain = 1.0 + 0.08 * (sk["fbm"](x * 28, y * 28, z * 28, oct=3, seed=71) - 0.5) + 0.03 * (sk["fbm"](x * 220, y * 220, z * 220, oct=2, seed=72) - 0.5)
    plaid = np.clip(plaid * grain[..., None], 0.0, 1.0)
    col = np.where(shirt[..., None], plaid, col)

    # Pointed shirt collar around neck (slightly darker crease + crisp collar tips in front)
    collar_ring = shirt & ~arm & (z > 1.462 * SC) & (z <= zn) & ((np.abs(x) < 0.072 * SC) | ~front)
    collar_tip = shirt & front & ~arm & (z > 1.435 * SC) & (z <= 1.472 * SC) & (np.abs(x) > 0.012 * SC) & (np.abs(x) < 0.058 * SC) & ((z - 1.435 * SC) > np.abs(np.abs(x) - 0.034 * SC) * 0.75)
    collar = collar_ring | collar_tip
    collar_edge = collar & ((z < 1.467 * SC) | (np.abs(np.abs(x) - 0.012 * SC) < 0.004 * SC))
    col = np.where(collar[..., None], col * 0.94, col)
    col = np.where(collar_edge[..., None], col * 0.72, col)
    hgt = hgt + 0.00055 * collar - 0.00035 * collar_edge

    # Center button placket (vertical dark/red strip with 6 pearl western snap buttons)
    placket = shirt & front & ~arm & (np.abs(x) < 0.011 * SC) & (z < 1.485 * SC) & (z > 1.035 * SC)
    placket_seam = placket & (np.abs(np.abs(x) - 0.010 * SC) < 0.002 * SC)
    col = np.where(placket[..., None], col * 0.88, col)
    col = np.where(placket_seam[..., None], col * 0.65, col)
    hgt = hgt + 0.00045 * placket - 0.0003 * placket_seam
    for k in range(7):
        bz = (1.468 - 0.064 * k) * SC
        dot = shirt & front & ~arm & (np.hypot(x, z - bz) < 0.0052 * SC)
        rim = shirt & front & ~arm & (np.hypot(x, z - bz) < 0.0068 * SC) & ~dot
        col = np.where(rim[..., None], np.array((0.18, 0.16, 0.16)), col)
        col = np.where(dot[..., None], np.array((0.86, 0.84, 0.80)), col)
        hgt = hgt + 0.0006 * dot

    # Twin Western Chest Flap Pockets (both left & right sides, matching reference photo!)
    for sx in (1, -1):
        px0, px1 = (0.034 if sx > 0 else -0.098) * SC, (0.098 if sx > 0 else -0.034) * SC
        pz0, pz1 = 1.285 * SC, 1.370 * SC
        cx_p = 0.5 * (px0 + px1)
        inside = shirt & front & ~arm & (x > px0) & (x < px1) & (z > pz0) & (z < pz1)
        edge = inside & ((x - px0 < 0.0038) | (px1 - x < 0.0038) | (z - pz0 < 0.0038) | (pz1 - z < 0.0042))
        # Pointed V flap at top of pocket
        flap_z = pz1 - 0.026 * SC + np.abs(x - cx_p) * 0.42
        flap = inside & (z >= flap_z)
        flap_seam = inside & (np.abs(z - flap_z) < 0.0035 * SC)
        snap = inside & (np.hypot(x - cx_p, z - (pz1 - 0.019 * SC)) < 0.0042 * SC)
        col = np.where(inside[..., None], col * 0.95, col)
        col = np.where(flap[..., None], col * 0.92, col)
        col = np.where((edge | flap_seam)[..., None], col * 0.65, col)
        col = np.where(snap[..., None], np.array((0.86, 0.85, 0.82)), col)
        hgt = hgt + 0.00035 * inside + 0.0003 * flap - 0.0004 * (edge | flap_seam) + 0.0005 * snap

    # Wrist cuffs (slightly darker fold + cuff button)
    cuff_edge = cuff_mask & (z > 0.0)
    col = np.where(cuff_mask[..., None], col * 0.86, col)
    hgt = hgt + 0.00045 * cuff_mask

    # Soft shirt wrinkle folds near waist where tucked into belt
    tuck_zone = shirt & ~arm & (z < 1.115 * SC)
    folds = np.sin(torso_ang * 14.0 + 0.6 * np.sin(z * 30.0)) * np.clip((1.115 * SC - z) / (0.08 * SC), 0.0, 1.0)
    col = np.where(tuck_zone[..., None], np.clip(col * (0.92 + 0.08 * folds)[..., None], 0, 1), col)
    hgt = hgt + 0.0009 * folds * tuck_zone

    rough = np.where(shirt, 0.86, rough)
    alpha = np.where(shirt, 0.0, alpha)
    return col, hgt, rough, alpha

# ---------------------------------------------------------------- white jogger pants + black belt + tan lace-up boots
def paint_ajarn_lower(sk, ras, col, hgt, rough, alpha):
    P, Nn, m = ras["P"], ras["N"], ras["mask"]
    x, y, z = P[..., 0], P[..., 1], P[..., 2]

    boot_top = 0.155 * SC
    cuff_top = 0.205 * SC
    belt_bot = 0.992 * SC
    belt_top = 1.040 * SC

    # 1. Crisp white cuffed jogger/chino trousers
    pants_mask = m & (z >= boot_top)
    white_base = np.array((0.92, 0.92, 0.90))
    grain = 1.0 + 0.055 * (sk["fbm"](x * 32, y * 32, z * 32, oct=3, seed=81) - 0.5) + 0.025 * (sk["fbm"](x * 240, y * 240, z * 240, oct=2, seed=82) - 0.5)
    # Subtle natural soft knee/ankle gather folds (crisp white joggers, no zebra banding)
    gather = np.sin(z * 68.0 + 1.8 * np.sin(x * 32.0)) * np.exp(-((z - 0.25 * SC) / (0.11 * SC)) ** 2)
    knee_fold = np.sin(z * 52.0) * np.exp(-((z - 0.52 * SC) / (0.08 * SC)) ** 2) * 0.4
    p_col = np.clip(white_base * (grain * (0.985 + 0.015 * gather + 0.012 * knee_fold))[..., None], 0.0, 1.0)
    col = np.where(pants_mask[..., None], p_col, col)
    hgt = hgt + (0.0004 * gather + 0.0003 * knee_fold) * pants_mask

    # Front fly & side pocket seams on white pants
    fly = pants_mask & (y < 0) & (np.abs(x) < 0.006 * SC) & (z > 0.85 * SC) & (z < belt_bot)
    col = np.where(fly[..., None], col * 0.86, col)
    hgt = hgt - 0.0003 * fly
    # Diagonal front side pockets
    for sx in (1, -1):
        px_line = sx * (0.115 + (z - 0.85) * 0.42) * SC
        pocket = pants_mask & (y < -0.02 * SC) & (z > 0.84 * SC) & (z < belt_bot - 0.01 * SC) & (np.abs(x - px_line) < 0.0045 * SC)
        col = np.where(pocket[..., None], col * 0.87, col)
        hgt = hgt - 0.00035 * pocket

    # Elastic ribbed ankle cuffs just above the boots
    cuff = pants_mask & (z >= boot_top) & (z < cuff_top)
    cuff_seam = pants_mask & (np.abs(z - cuff_top) < 0.0045 * SC)
    ribs = 0.5 + 0.5 * np.sin(np.arctan2(x - np.sign(x) * 0.098 * SC, -y) * 28.0)
    col = np.where(cuff[..., None], np.clip(col * (0.93 + 0.05 * ribs)[..., None], 0, 1), col)
    col = np.where(cuff_seam[..., None], col * 0.80, col)
    hgt = hgt + 0.00055 * cuff - 0.0004 * cuff_seam

    # 2. Black leather belt around waist + white belt loops + metallic silver buckle
    belt = m & (z >= belt_bot) & (z <= belt_top)
    leather_noise = 0.90 + 0.14 * sk["fbm"](x * 90, y * 90, z * 90, oct=2, seed=85)
    belt_col = np.array((0.065, 0.062, 0.065)) * leather_noise[..., None]
    belt_edge = belt & ((z - belt_bot < 0.004 * SC) | (belt_top - z < 0.004 * SC))
    col = np.where(belt[..., None], belt_col, col)
    col = np.where(belt_edge[..., None], col * 0.65, col)
    hgt = hgt + 0.0012 * belt - 0.0003 * belt_edge

    # White belt loops (4 loops spaced around waist)
    ang_w = np.arctan2(x, -y)
    loop_mask = np.zeros(m.shape, bool)
    for deg in (-32, 32, -135, 135):
        da = np.abs(np.arctan2(np.sin(ang_w - math.radians(deg)), np.cos(ang_w - math.radians(deg))))
        loop_mask |= m & (z >= belt_bot - 0.004 * SC) & (z <= belt_top + 0.004 * SC) & (da < 0.065)
    col = np.where(loop_mask[..., None], white_base * 0.92, col)
    hgt = hgt + 0.00055 * loop_mask

    # Metallic silver rectangular buckle at front center
    buckle_outer = m & (y < 0) & (np.abs(x) < 0.024 * SC) & (z >= belt_bot - 0.003 * SC) & (z <= belt_top + 0.003 * SC)
    buckle_inner = m & (y < 0) & (np.abs(x) < 0.015 * SC) & (z >= belt_bot + 0.006 * SC) & (z <= belt_top - 0.006 * SC)
    buckle_pin = m & (y < 0) & (np.abs(x) < 0.003 * SC) & (z >= belt_bot + 0.002 * SC) & (z <= belt_top - 0.002 * SC)
    buckle_metal = (buckle_outer & ~buckle_inner) | buckle_pin
    silver = np.array((0.80, 0.82, 0.85))
    col = np.where(buckle_metal[..., None], silver, col)
    hgt = hgt + 0.0009 * buckle_metal

    # 3. Warm tan/brown lace-up boots (high ankle boots up to boot_top = 0.155)
    boots = m & (z < boot_top)
    fx = 0.098 * SC
    lx = np.abs(x) - fx  # across foot
    tan_leather = np.array((0.60, 0.39, 0.23))
    dark_leather = np.array((0.38, 0.24, 0.14))
    sole_dark = np.array((0.12, 0.09, 0.07))
    lace_red_brown = np.array((0.52, 0.16, 0.13))  # subtle nod to the boots' red/brown laces in reference!

    l_grain = 0.90 + 0.18 * sk["fbm"](x * 110, y * 110, z * 110, oct=3, seed=91)
    # Slight darker burnishing at toe cap and heel
    toe_shade = np.clip((-y - 0.115 * SC) / (0.06 * SC), 0.0, 1.0)
    heel_shade = np.clip((y - 0.02 * SC) / (0.06 * SC), 0.0, 1.0)
    b_col = tan_leather * (1 - 0.28 * np.maximum(toe_shade, heel_shade))[..., None] * l_grain[..., None]
    col = np.where(boots[..., None], np.clip(b_col, 0, 1), col)

    # Dark rubber boot sole + welt trim
    sole = boots & (z < 0.024 * SC)
    welt = boots & (z >= 0.024 * SC) & (z < 0.031 * SC)
    col = np.where(sole[..., None], sole_dark, col)
    col = np.where(welt[..., None], dark_leather * 0.75, col)
    hgt = hgt + 0.0007 * sole + 0.0004 * welt

    # Boot collar cuff at top of ankle
    b_collar = boots & (z > boot_top - 0.015 * SC)
    col = np.where(b_collar[..., None], dark_leather * 0.95, col)
    hgt = hgt + 0.0005 * b_collar

    # Front tongue + criss-cross laces along instep & ankle front
    front_boot = boots & (y < -0.025 * SC) & (z >= 0.038 * SC) & (z < boot_top - 0.010 * SC) & (np.abs(lx) < 0.018 * SC)
    tongue = front_boot & (np.abs(lx) < 0.014 * SC)
    # Diagonal X-laces along instep (y) and up ankle (z)
    lace_coord = z * 1.15 - y * 0.95
    lace_x1 = np.abs(np.sin((lace_coord + lx * 0.85) * 145.0)) > 0.82
    lace_x2 = np.abs(np.sin((lace_coord - lx * 0.85) * 145.0)) > 0.82
    laces = front_boot & (lace_x1 | lace_x2)
    eyelets = front_boot & (np.abs(np.abs(lx) - 0.015 * SC) < 0.0035 * SC) & (np.sin(lace_coord * 145.0) > 0.5)
    col = np.where(tongue[..., None], dark_leather * 0.88, col)
    col = np.where(laces[..., None], lace_red_brown, col)
    col = np.where(eyelets[..., None], np.array((0.65, 0.55, 0.35)), col)
    hgt = hgt - 0.0003 * tongue + 0.00075 * laces

    rough = np.where(pants_mask, 0.88, rough)
    rough = np.where(belt, 0.38, rough)
    rough = np.where(buckle_metal, 0.22, rough)
    rough = np.where(boots, 0.52, rough)
    rough = np.where(sole, 0.78, rough)
    alpha = np.where(pants_mask | belt | boots, 0.0, alpha)
    return col, hgt, rough, alpha

# ---------------------------------------------------------------- hair: Hair_long_grey
def paint_hair_textures():
    """512x512 salt-and-pepper silver-grey flowing hair strand texture (Color + Normal + Roughness)."""
    n = 512
    u = (np.arange(n) + 0.5) / n
    v = (np.arange(n) + 0.5) / n
    U, V = np.meshgrid(u, v)

    # Fine vertical hair strands with organic salt-and-pepper silver streaks (matching reference photo!)
    ang = U * 2.0 * math.pi
    s1 = np.sin(ang * 38.0 + 1.8 * np.sin(V * 7.0))
    s2 = np.sin(ang * 95.0 + 3.1 * np.sin(V * 13.0 + 1.2))
    s3 = np.sin(ang * 190.0 + 2.0 * np.cos(V * 19.0))
    streak = 0.5 + 0.25 * s1 + 0.16 * s2 + 0.09 * s3

    # Subtle darker charcoal roots/tips + cool silver-grey mid-lengths
    dark_grey = np.array((0.28, 0.30, 0.34))
    mid_silver = np.array((0.50, 0.53, 0.58))
    bright_silver = np.array((0.74, 0.77, 0.81))

    # V = 0 near crown, V = 1 near shoulder tips (slightly darker charcoal near lower/inner layers)
    root_shade = 0.86 + 0.14 * np.clip(V * 2.2, 0.0, 1.0) * (1.0 - 0.18 * np.clip((V - 0.65) / 0.35, 0.0, 1.0))
    t_hi = np.clip((streak - 0.42) / 0.52, 0.0, 1.0)
    t_lo = np.clip(streak / 0.55, 0.0, 1.0)
    col = dark_grey * (1 - t_lo[..., None]) + mid_silver * t_lo[..., None]
    col = col * (1 - t_hi[..., None] * 0.72) + bright_silver * (t_hi[..., None] * 0.72)
    col = np.clip(col * root_shade[..., None], 0.0, 1.0)

    # Strand normal map (subtle horizontal groove slope from derivative of strands)
    ds_du = (38.0 * 0.25 * np.cos(ang * 38.0 + 1.8 * np.sin(V * 7.0))
             + 95.0 * 0.16 * np.cos(ang * 95.0 + 3.1 * np.sin(V * 13.0 + 1.2)))
    nx = np.clip(-ds_du * 0.022, -0.45, 0.45)
    ny = np.zeros_like(nx)
    nz = np.sqrt(np.maximum(0.05, 1.0 - nx * nx))
    nrm = np.stack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, nz * 0.5 + 0.5], axis=-1)
    rough = np.clip(0.56 - 0.14 * t_hi, 0.35, 0.75)

    base = os.path.join(TEX, "ajarndam_hair")
    save_rgba(col, np.ones((n, n)), base + "_Color.png")

    def save_rgb(arr, path):
        img = bpy.data.images.new("_hr", n, n, alpha=False)
        px = np.concatenate([np.clip(arr, 0, 1), np.ones((n, n, 1))], -1).astype(np.float32)
        img.pixels.foreach_set(px.ravel())
        img.filepath_raw = path
        img.file_format = 'PNG'
        img.save()
        bpy.data.images.remove(img)

    save_rgb(nrm, base + "_Normal.png")
    save_rgb(np.stack([rough, rough, rough], -1), base + "_Roughness.png")
    return base

def build_hair_long_grey(body, rig):
    """Center-parted long flowing salt-and-pepper silver-grey hair draping cleanly over shoulders."""
    hns = load_ns(os.path.join(OLD, "build_hair.py"))
    R = math.radians
    sym = hns["sym"]
    key = hns["key"]

    hair_tex = paint_hair_textures()
    m = tex_material("HairSilverGrey", hair_tex, with_normal=True)
    m.diffuse_color = (0.50, 0.53, 0.58, 1.0)
    hns["COLORS"]["HairSilverGrey"] = (0.50, 0.53, 0.58)

    head = hns["Head"](body, rig)
    b = hns["Build"](head, ["HairSilverGrey"])
    h, s = b.h, b.h.s

    # Dense smooth azimuth sampling all around the head (no blocky separate noodle tubes!)
    az = [R(a) for a in sorted(set(range(0, 360, 10)) | {a % 360 for a in range(-72, 73, 5)})]

    # Natural center-part hairline: open forehead & brow, sweeping smoothly down temples & ears
    hairline = sym([
        (0, R(45)),
        (18, R(41)),
        (34, R(32)),
        (52, R(16)),
        (80, R(4)),
        (120, R(-10)),
        (180, R(-20)),
    ])

    # Sleeker realistic crown + sculpted strand ridges + soft center-part dip
    def thick(th, ph):
        deg = abs(math.degrees(math.atan2(math.sin(th), math.cos(th))))
        part_dip = 0.60 * math.exp(-(deg / 10.0) ** 2) * key(ph, [(R(25), 0.0), (R(55), 1.0)])
        base = 0.0145 + 0.0055 * key(deg, [(0, 0.0), (55, 1.0), (140, 0.8), (180, 0.65)])
        ridges = 0.0026 * math.sin(th * 22.0) * key(ph, [(R(75), 0.0), (R(25), 1.0)])
        wavy = 0.0038 * noise.noise(h.dir(th, ph) * 7.5)
        return max(0.0075, base * (1.0 - part_dip) + ridges + wavy)

    # Flowing shoulder-length curtain: open face (|az| < 36°), framing cheeks/jaw, draping past collarbones
    hem = sym([
        (0, 1.0),
        (34, 1.0),
        (46, -0.05),
        (60, -0.22),
        (82, -0.30),
        (115, -0.32),
        (180, -0.35),
    ])

    flare = sym([
        (0, 0.0),
        (38, 0.004),
        (62, 0.020),
        (95, 0.032),
        (140, 0.026),
        (180, 0.022),
    ])

    b.shell(
        az, True, lambda th: R(90), hairline, thick,
        hem=hem, flare=flare, tip=0.0085,
        rows=9, drop_rows=12, clear=0.011,
        jitter=0.028, jitter_f=8.5, xrelax=3,
    )

    ob = b.finish("Hair_long_grey", rig)
    # Assign cylindrical UVs (u = azimuth around head, v = crown -> tips) for flowing silver strand texture!
    me = ob.data
    uv_lay = me.uv_layers.new(name="UVMap")
    z_top = max(v.co.z for v in me.vertices)
    z_bot = min(v.co.z for v in me.vertices)
    span = max(z_top - z_bot, 0.05)
    for p in me.polygons:
        for li, vi in zip(p.loop_indices, p.vertices):
            co = me.vertices[vi].co
            ang = math.atan2(co.x - h.C.x, -(co.y - h.C.y))
            u_ = (ang / (2.0 * math.pi)) % 1.0
            v_ = min(1.0, max(0.0, (z_top - co.z) / span))
            uv_lay.data[li].uv = (u_, v_)

    me.materials.clear()
    me.materials.append(m)

    # Move into Accessories collection
    coll = bpy.data.collections.get("Accessories") or bpy.data.collections.new("Accessories")
    if coll.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(coll)
    for uc in list(ob.users_collection):
        uc.objects.unlink(ob)
    coll.objects.link(ob)

    # Smooth head -> neck -> chest skinning so long hair drapes naturally when turning head!
    hns["bind_to_body"](ob, rig)
    return ob

# ---------------------------------------------------------------- sunglasses: Glasses_shades
def paint_glasses_textures():
    """256x256 PBR texture pack for Glasses_shades:
    UV u < 0.5 = sleek dark smoked reflective lenses
    UV u >= 0.5 = metallic gunmetal/silver frame & temples"""
    n = 256
    u = (np.arange(n) + 0.5) / n
    v = (np.arange(n) + 0.5) / n
    U, V = np.meshgrid(u, v)
    is_frame = U >= 0.5

    # Lens: sleek dark smoked charcoal with subtle cool reflection gradient top-to-bottom
    lens_col = np.zeros((n, n, 3))
    lens_col[..., 0] = 0.045 + 0.035 * V
    lens_col[..., 1] = 0.050 + 0.040 * V
    lens_col[..., 2] = 0.058 + 0.048 * V

    # Frame: gunmetal silver
    frame_col = np.broadcast_to(np.array((0.42, 0.44, 0.47)), (n, n, 3)).copy()
    col = np.where(is_frame[..., None], frame_col, lens_col)
    rough = np.where(is_frame, 0.28, 0.08)
    metal = np.where(is_frame, 0.85, 0.35)

    base = os.path.join(TEX, "ajarndam_glasses")
    save_rgba(col, np.ones((n, n)), base + "_Color.png")

    def save_gray(arr, path):
        img = bpy.data.images.new("_g", n, n, alpha=False)
        px = np.stack([arr, arr, arr, np.ones_like(arr)], -1).astype(np.float32)
        img.pixels.foreach_set(px.ravel())
        img.filepath_raw = path
        img.file_format = 'PNG'
        img.save()
        bpy.data.images.remove(img)

    save_gray(rough, base + "_Roughness.png")
    save_gray(metal, base + "_Metallic.png")
    return base

def build_glasses_shades(body, rig, fr, meta):
    """Stylish slightly oversized dark aviator/wraparound sunglasses fitted accurately to male_elder_head."""
    base_tex = paint_glasses_textures()
    m = bpy.data.materials.new("GlassesShades")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    for sfx, inp, nc in (("_Color", "Base Color", False), ("_Roughness", "Roughness", True), ("_Metallic", "Metallic", True)):
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = bpy.data.images.load(base_tex + sfx + ".png", check_existing=False)
        if nc:
            tn.image.colorspace_settings.name = "Non-Color"
        nt.links.new(tn.outputs["Color"], bsdf.inputs[inp])

    # Measure exact head coordinates from Frame (fr)
    C = Vector(fr.C)
    F = Vector(fr.F)
    Lr = Vector(fr.L)
    U = Vector(fr.U)
    s = fr.s
    # Eye plane center on face surface
    eye_center = C + U * meta["eye_h"] + F * (meta["RF"] + 0.011 * s)

    bm = bmesh.new()
    uv_lay = bm.loops.layers.uv.new("UVMap")

    def tag_uv(faces, is_frame):
        for f in faces:
            for loop in f.loops:
                if is_frame:
                    loop[uv_lay].uv = (0.75, 0.5)
                else:
                    # map lens vertical gradient to V
                    rel_z = (loop.vert.co - eye_center).dot(U) / (0.042 * s) + 0.5
                    loop[uv_lay].uv = (0.25, max(0.05, min(0.95, rel_z)))

    def add_tube(pts, radii, sides=8, is_frame=True, closed=False):
        before = set(bm.faces)
        n = len(pts)
        t0 = (pts[1] - pts[0]).normalized()
        nv = (Vector((0, 0, 1)) if abs(t0.z) < 0.9 else Vector((1, 0, 0)))
        nv = (nv - t0 * nv.dot(t0)).normalized()
        rings = []
        for i, p in enumerate(pts):
            a = pts[(i - 1) % n] if (closed or i > 0) else pts[0]
            b = pts[(i + 1) % n] if (closed or i < n - 1) else pts[-1]
            t = (b - a).normalized()
            nv = (nv - t * nv.dot(t)).normalized()
            bv = t.cross(nv)
            r = radii[i]
            rings.append([bm.verts.new(p + (nv * math.cos(k * 2 * math.pi / sides) + bv * math.sin(k * 2 * math.pi / sides)) * r) for k in range(sides)])
        for i in range(n if closed else n - 1):
            A, B = rings[i], rings[(i + 1) % n]
            for k in range(sides):
                bm.faces.new((A[k], A[(k + 1) % sides], B[(k + 1) % sides], B[k]))
        if not closed:
            bm.faces.new(rings[0][::-1])
            bm.faces.new(rings[-1])
        tag_uv([f for f in bm.faces if f not in before], is_frame)

    # Aviator / wraparound teardrop lens contour (sx = +1 left eye, -1 right eye)
    # Slightly curved around face (wrap) for stylish rockstar/guru look!
    def lens_point(sx, u_local, v_local, fwd_off=0.0):
        # u_local: -1 inner (nose) .. +1 outer (temple)
        # v_local: -1 bottom .. +1 top
        lat = sx * (0.0375 + u_local * 0.0285) * s
        ver = (v_local * 0.0225 - 0.0025) * s
        # Wrap curve back toward temples as |lat| increases
        wrap_back = -((abs(lat) / s) ** 2) * 2.2 * s
        return eye_center + Lr * lat + U * ver + F * (wrap_back + fwd_off * s)

    # Contour points around one lens (aviator rounded-shield silhouette)
    contour = [
        (-0.92, 0.72),   # inner top
        (-0.30, 0.96),   # top inner-mid
        (0.45, 0.95),    # top outer-mid
        (0.98, 0.65),    # outer top corner
        (1.02, 0.05),    # outer mid
        (0.84, -0.68),   # outer lower
        (0.32, -1.00),   # bottom outer-mid (teardrop dip)
        (-0.38, -0.92),  # bottom inner
        (-0.88, -0.45),  # inner lower
        (-0.98, 0.15),   # inner mid
    ]

    for sx in (1, -1):
        # 1. Lens plate (front + back faces with thickness 0.0025*s so it renders cleanly from all angles)
        before = set(bm.faces)
        c_front = bm.verts.new(lens_point(sx, 0.0, 0.0, 0.0035))
        c_back = bm.verts.new(lens_point(sx, 0.0, 0.0, 0.0005))
        ring_f = [bm.verts.new(lens_point(sx, u_, v_, 0.0028)) for u_, v_ in contour]
        ring_b = [bm.verts.new(lens_point(sx, u_, v_, 0.0002)) for u_, v_ in contour]
        nc = len(contour)
        for i in range(nc):
            j = (i + 1) % nc
            if sx > 0:
                bm.faces.new((c_front, ring_f[i], ring_f[j]))
                bm.faces.new((c_back, ring_b[j], ring_b[i]))
            else:
                bm.faces.new((c_front, ring_f[j], ring_f[i]))
                bm.faces.new((c_back, ring_b[i], ring_b[j]))
        tag_uv([f for f in bm.faces if f not in before], is_frame=False)

        # 2. Metallic rim tube around lens
        rim_pts = [lens_point(sx, u_, v_, 0.0018) for u_, v_ in contour]
        add_tube(rim_pts, [0.0028 * s] * nc, sides=7, is_frame=True, closed=True)

        # 3. Temple arm going back over the ear
        hinge = lens_point(sx, 1.00, 0.42, 0.001)
        t_pts = [
            hinge,
            hinge + Lr * (sx * 0.007 * s) - F * (0.015 * s),
            eye_center + Lr * (sx * 0.072 * s) + U * (0.005 * s) - F * (0.055 * s),
            eye_center + Lr * (sx * 0.074 * s) + U * (0.002 * s) - F * (0.105 * s),
            eye_center + Lr * (sx * 0.071 * s) - U * (0.014 * s) - F * (0.128 * s),
            eye_center + Lr * (sx * 0.067 * s) - U * (0.030 * s) - F * (0.136 * s),
        ]
        add_tube(t_pts, [0.0032 * s, 0.0030 * s, 0.0026 * s, 0.0024 * s, 0.0022 * s, 0.0018 * s], sides=6, is_frame=True)

    # 4. Aviator double bridge (upper brow bar + lower nose bridge)
    # Upper brow bar
    top_pts = [
        lens_point(-1, -0.55, 0.88, 0.0025),
        eye_center + U * (0.0165 * s) + F * (0.0045 * s),
        lens_point(1, -0.55, 0.88, 0.0025),
    ]
    add_tube(top_pts, [0.0024 * s, 0.0026 * s, 0.0024 * s], sides=6, is_frame=True)
    # Lower nose bridge
    mid_pts = [
        lens_point(-1, -0.94, 0.25, 0.0022),
        eye_center + U * (0.0055 * s) + F * (0.0055 * s),
        lens_point(1, -0.94, 0.25, 0.0022),
    ]
    add_tube(mid_pts, [0.0023 * s, 0.0025 * s, 0.0023 * s], sides=6, is_frame=True)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("Glasses_shades")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(m)

    ob = bpy.data.objects.new("Glasses_shades", me)
    coll = bpy.data.collections.get("Accessories") or bpy.data.collections.new("Accessories")
    if coll.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(coll)
    coll.objects.link(ob)
    ob.parent = rig
    ob.matrix_parent_inverse = rig.matrix_world.inverted()
    ob.vertex_groups.new(name="head").add(range(len(me.vertices)), 1.0, 'REPLACE')
    ob.modifiers.new("Armature", 'ARMATURE').object = rig
    return ob

# ---------------------------------------------------------------- export helpers
def tex_material(name, base, with_normal=True):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    def t(sfx, nc):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = bpy.data.images.load(base + sfx + ".png", check_existing=False)
        if nc:
            n.image.colorspace_settings.name = "Non-Color"
        return n
    nt.links.new(t("_Color", False).outputs["Color"], b.inputs["Base Color"])
    nt.links.new(t("_Roughness", True).outputs["Color"], b.inputs["Roughness"])
    if with_normal and os.path.exists(base + "_Normal.png"):
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(t("_Normal", True).outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    if os.path.exists(base + "_Metallic.png"):
        nt.links.new(t("_Metallic", True).outputs["Color"], b.inputs["Metallic"])
    return m

def split_body(body):
    me = body.data
    def key(co, c):
        return (round(co.x, 5), round(co.y, 5), round(co.z, 5), round(c.x, 5), round(c.y, 5), round(c.z, 5))
    nrm = {}
    for p in me.polygons:
        for li in p.loop_indices:
            nrm[key(me.vertices[me.loops[li].vertex_index].co, p.center)] = me.corner_normals[li].vector.copy()
    pieces = {}
    for k, name in enumerate(("BodyHead", "BodyUpper", "BodyLower")):
        ob = body.copy()
        ob.data = me.copy()
        ob.name = name
        ob.data.name = name
        for c in body.users_collection:
            c.objects.link(ob)
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        lay = bm.faces.layers.int.get("part")
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[lay] != k], context='FACES')
        bm.to_mesh(ob.data)
        bm.free()
        pm = ob.data
        pm.normals_split_custom_set([nrm[key(pm.vertices[pm.loops[li].vertex_index].co, p.center)] for p in pm.polygons for li in p.loop_indices])
        pieces[name] = ob
    return pieces

def pose_action(rig, name, frac):
    try:
        with bpy.data.libraries.load(os.path.join(MODELS, "mocap", "out", "human_base_mocap.blend")) as (src, dst):
            dst.actions = [name]
        act = dst.actions[0]
        for pb in rig.pose.bones:
            pb.rotation_mode = "QUATERNION"
            for c in pb.constraints:
                c.mute = True
        if not rig.animation_data:
            rig.animation_data_create()
        rig.animation_data.action = act
        try:
            rig.animation_data.action_slot = act.slots[0]
        except Exception:
            pass
        f0, f1 = act.frame_range
        bpy.context.scene.frame_set(int(f0 + frac * (f1 - f0)))
        bpy.context.view_layer.update()
        return
    except Exception:
        pass
    # Fallback procedural natural pose (Blender 4.2 compatible when mocap .blend is v5)
    rest(rig)
    def rot(bname, rx, ry, rz):
        pb = rig.pose.bones.get(bname)
        if pb:
            pb.rotation_mode = "XYZ"
            pb.rotation_euler = (math.radians(rx), math.radians(ry), math.radians(rz))
    if name == "idle":
        # Natural relaxed standing pose (arms lowered gently from A-pose)
        rot("upper_arm.L", 0, 0, 26)
        rot("upper_arm.R", 0, 0, -26)
        rot("forearm.L", 12, 0, 4)
        rot("forearm.R", 12, 0, -4)
        rot("head", 2, -5, 0)
    elif name == "walk":
        rot("thigh.L", -20, 0, 0)
        rot("shin.L", 16, 0, 0)
        rot("thigh.R", 18, 0, 0)
        rot("shin.R", 22, 0, 0)
        rot("upper_arm.L", 16, 0, 28)
        rot("forearm.L", 16, 0, 0)
        rot("upper_arm.R", -14, 0, -28)
        rot("forearm.R", 18, 0, 0)
        rot("chest", 0, 5, 0)
        rot("head", 0, -4, 0)
    bpy.context.view_layer.update()

def rest(rig):
    if rig.animation_data:
        rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0, 0, 0)
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
    bpy.context.view_layer.update()

# ---------------------------------------------------------------- render preview sheet
def render_preview(rig, shown_obs, tex_bases):
    sc = bpy.context.scene
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            sc.render.engine = eng
            break
        except TypeError:
            pass
    sc.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new("_W")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.20, 0.22, 0.25, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.85

    lights = []
    for n, rot, e in (("_key", (52, 0, -32), 3.4), ("_fill", (68, 0, 58), 1.3), ("_back", (58, 0, 175), 1.4)):
        l = bpy.data.objects.new(n, bpy.data.lights.new(n, 'SUN'))
        l.data.energy = e
        l.rotation_euler = tuple(math.radians(v) for v in rot)
        sc.collection.objects.link(l)
        lights.append(l)

    cam = bpy.data.objects.new("_cam", bpy.data.cameras.new("_cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = 'ORTHO'

    # Apply skin-tinted temporary material ONLY to BodyHead (BodyUpper & LowerWide already have baked opaque textures!)
    saved_mats = {}
    tmp_files = []
    for ob_name, base in tex_bases.items():
        if ob_name != "BodyHead":
            continue
        ob = bpy.data.objects[ob_name]
        saved_mats[ob_name] = list(ob.data.materials)
        im = bpy.data.images.load(base + "_Color.png", check_existing=False)
        a = np.empty(im.size[0] * im.size[1] * 4, np.float32)
        im.pixels.foreach_get(a)
        a = a.reshape(im.size[1], im.size[0], 4)
        bpy.data.images.remove(im)
        tp = os.path.join(OUT, f"_prev_tint_{ob_name}.png")
        save_rgba(tinted(a[..., :3], a[..., 3], PREVIEW_TINT), np.ones(a.shape[:2]), tp)
        tmp_files.append(tp)
        mat_p = bpy.data.materials.new("_Prev_" + ob_name)
        mat_p.use_nodes = True
        nt = mat_p.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        for p_, inp, nc in ((tp, "Base Color", False), (base + "_Roughness.png", "Roughness", True)):
            tn = nt.nodes.new("ShaderNodeTexImage")
            tn.image = bpy.data.images.load(p_, check_existing=False)
            if nc:
                tn.image.colorspace_settings.name = "Non-Color"
            nt.links.new(tn.outputs["Color"], bsdf.inputs[inp])
        if os.path.exists(base + "_Normal.png"):
            tn = nt.nodes.new("ShaderNodeTexImage")
            tn.image = bpy.data.images.load(base + "_Normal.png", check_existing=False)
            tn.image.colorspace_settings.name = "Non-Color"
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        ob.data.materials.clear()
        ob.data.materials.append(mat_p)

    for o in bpy.data.objects:
        if o.type == 'MESH':
            o.hide_render = o not in shown_obs

    def shot(tgt, d, ortho, res):
        sc.render.resolution_x, sc.render.resolution_y = res
        d = Vector(d).normalized()
        cam.location = Vector(tgt) + d * 6
        cam.rotation_euler = (Vector(tgt) - cam.location).to_track_quat('-Z', 'Y').to_euler()
        cam.data.ortho_scale = ortho
        p = os.path.join(OUT, "_prev_shot.png")
        sc.render.filepath = p
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(p)
        a = np.empty(im.size[0] * im.size[1] * 4, np.float32)
        im.pixels.foreach_get(a)
        arr = a.reshape(im.size[1], im.size[0], 4).copy()
        bpy.data.images.remove(im)
        os.remove(p)
        return arr

    # Idle pose shots: Front, 3/4 Front, Side, Back, plus Walk stride & Close-up Face!
    pose_action(rig, "idle", 0.25)
    H = 1.84 * SC
    s_front = shot((0, 0, H * 0.50), (0.0, -1.0, 0.05), H * 1.08, (360, 640))
    s_34 = shot((0, 0, H * 0.50), (0.50, -0.86, 0.08), H * 1.08, (360, 640))
    s_side = shot((0, 0, H * 0.50), (1.0, -0.08, 0.04), H * 1.08, (360, 640))
    s_back = shot((0, 0, H * 0.50), (-0.28, 0.96, 0.06), H * 1.08, (360, 640))

    hb = rig.pose.bones["head"]
    hc = rig.matrix_world @ ((hb.head + hb.tail) * 0.5)
    s_face_f = shot(hc + Vector((0, 0, -0.05 * SC)), (0.08, -1.0, 0.03), 0.44 * SC, (360, 320))
    s_face_34 = shot(hc + Vector((0, 0, -0.05 * SC)), (0.62, -0.78, 0.04), 0.44 * SC, (360, 320))

    # Walk pose check (verify hair & pants & boots deform cleanly!)
    pose_action(rig, "walk", 0.30)
    s_walk = shot((0, 0, H * 0.50), (0.55, -0.84, 0.07), H * 1.12, (360, 640))

    # Stack closeups vertically (640 tall) to align with full body shots
    col_close = np.concatenate([s_face_34, s_face_f], axis=0)  # bottom=3/4, top=front in numpy row order
    sheet = np.concatenate([s_front, s_34, s_side, s_back, s_walk, col_close], axis=1)

    prev_path = os.path.join(OUT, "ajarn_dam_preview.png")
    img = bpy.data.images.new("_sheet", sheet.shape[1], sheet.shape[0])
    img.pixels.foreach_set(sheet.ravel())
    img.filepath_raw = prev_path
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)
    if EXTRA_PREVIEW:
        os.makedirs(os.path.dirname(EXTRA_PREVIEW), exist_ok=True)
        shutil.copyfile(prev_path, EXTRA_PREVIEW)

    # Restore real materials & clean up temp objects
    rest(rig)
    for ob_name, mats in saved_mats.items():
        ob = bpy.data.objects[ob_name]
        ob.data.materials.clear()
        for mm in mats:
            ob.data.materials.append(mm)
    for o in lights + [cam]:
        bpy.data.objects.remove(o, do_unlink=True)
    for tp in tmp_files:
        if os.path.exists(tp):
            os.remove(tp)
    L("rendered preview:", prev_path)

# ---------------------------------------------------------------- main
try:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    base_fbx = os.path.join(HERE, "upload", "villager_male.fbx")
    bpy.ops.import_scene.fbx(filepath=base_fbx)
    shutil.rmtree(base_fbx[:-4] + ".fbm", ignore_errors=True)

    rig = bpy.data.objects["HumanRig"]
    rig.scale = (1.0, 1.0, 1.0)
    rest(rig)

    body_head = bpy.data.objects["BodyHead"]
    body_upper = bpy.data.objects["BodyUpper"]
    lower_wide = bpy.data.objects["LowerWide"]

    # Remove unused meshes from base FBX so scene only keeps Ajarn Dam pieces
    keep_names = {"HumanRig", "BodyHead", "BodyUpper", "LowerWide"}
    for o in list(bpy.data.objects):
        if o.name not in keep_names:
            bpy.data.objects.remove(o, do_unlink=True)

    # Create temporary joined body (Head + Upper + LowerWide) for Frame & Hair BVH collision
    copies = []
    for src_ob in (body_head, body_upper, lower_wide):
        c = src_ob.copy()
        c.data = src_ob.data.copy()
        bpy.context.scene.collection.objects.link(c)
        copies.append(c)
    bpy.ops.object.select_all(action='DESELECT')
    for c in copies:
        c.select_set(True)
    bpy.context.view_layer.objects.active = copies[0]
    bpy.ops.object.join()
    body_temp = bpy.context.active_object
    body_temp.name = "_BodyTemp"
    # Merge seam vertices so Head + Upper + Lower form one connected mesh island (needed by build_hair.Head)
    bm_t = bmesh.new()
    bm_t.from_mesh(body_temp.data)
    bmesh.ops.remove_doubles(bm_t, verts=bm_t.verts, dist=2e-3)
    bm_t.to_mesh(body_temp.data)
    bm_t.free()
    bpy.context.view_layer.update()

    sk = load_ns(os.path.join(OLD, "build_skin.py"))
    sk["N"] = 2 * RES
    for k in ("male", "elder_male"):
        sk["LOOK"][k] = dict(sk["LOOK"][k], skin=SKIN_BASE)

    fr = sk["Frame"](body_temp, rig)
    meta = face_landmarks(fr)
    L("head landmarks:", {k: round(v, 4) for k, v in meta.items()})

    # 1. Paint m_ajarndam_upper on BodyUpper's exact UVMap
    up_uv = get_uv_array(body_upper.data)
    up_fr = ObjFrame(body_upper, fr)
    ras_up = rasterise(body_upper, up_fr, up_uv, [p.index for p in body_upper.data.polygons])
    col, hgt, rough = sk["paint_body"](ras_up, meta, "elder_male", False)
    alpha = np.ones(col.shape[:2])
    col, hgt, rough, alpha = paint_ajarn_upper(sk, ras_up, col, hgt, rough, alpha)
    m = ras_up["mask"]
    col, _ = sk["dilate"](col, m, 8)
    hgt, _ = sk["dilate"](hgt, m, 8)
    rough, _ = sk["dilate"](rough, m, 8)
    alpha, _ = sk["dilate"](alpha, m, 8)
    pp, _ = sk["dilate"](ras_up["ppm"], m, 8)
    nrm = sk["normal_from_height"](hgt, np.maximum(pp, 1.0), np.maximum(pp, 1.0))
    up_base = os.path.join(TEX, "m_ajarndam_upper")
    # Bake warm elder skin tint on hands & export fully opaque (alpha = 1) so Studio 3D Importer
    # renders plaid shirt & hands cleanly out-of-the-box without manual AlphaMode = TintMask edits!
    col_opaque_up = tinted(col, alpha, PREVIEW_TINT)
    save_rgba(col_opaque_up, np.ones(alpha.shape), up_base + "_Color.png")
    sk["save_png"](nrm, up_base + "_Normal.png", True)
    sk["save_png"](rough, up_base + "_Roughness.png", True)
    L("painted upper:", up_base)

    # 2. Paint m_ajarndam_lower on LowerWide's exact UVMap
    lw_uv = get_uv_array(lower_wide.data)
    lw_fr = ObjFrame(lower_wide, fr)
    ras_lo = rasterise(lower_wide, lw_fr, lw_uv, [p.index for p in lower_wide.data.polygons])
    col, hgt, rough = sk["paint_body"](ras_lo, meta, "elder_male", False)
    alpha = np.ones(col.shape[:2])
    col, hgt, rough, alpha = paint_ajarn_lower(sk, ras_lo, col, hgt, rough, alpha)
    m = ras_lo["mask"]
    col, _ = sk["dilate"](col, m, 8)
    hgt, _ = sk["dilate"](hgt, m, 8)
    rough, _ = sk["dilate"](rough, m, 8)
    alpha, _ = sk["dilate"](alpha, m, 8)
    pp, _ = sk["dilate"](ras_lo["ppm"], m, 8)
    nrm = sk["normal_from_height"](hgt, np.maximum(pp, 1.0), np.maximum(pp, 1.0))
    lo_base = os.path.join(TEX, "m_ajarndam_lower")
    col_opaque_lo = tinted(col, alpha, PREVIEW_TINT)
    save_rgba(col_opaque_lo, np.ones(alpha.shape), lo_base + "_Color.png")
    sk["save_png"](nrm, lo_base + "_Normal.png", True)
    sk["save_png"](rough, lo_base + "_Roughness.png", True)
    L("painted lower:", lo_base)

    # 3. Build custom Hair_long_grey & Glasses_shades using _BodyTemp BVH
    hair_ob = build_hair_long_grey(body_temp, rig)
    glasses_ob = build_glasses_shades(body_temp, rig, fr, meta)
    bpy.data.objects.remove(body_temp, do_unlink=True)
    L("built Hair_long_grey tris:", sum(len(p.vertices) - 2 for p in hair_ob.data.polygons))
    L("built Glasses_shades tris:", sum(len(p.vertices) - 2 for p in glasses_ob.data.polygons))

    head_base = os.path.join(TEX, "male_elder_male_head")
    tex_map = {
        "BodyHead": head_base,
        "BodyUpper": up_base,
        "LowerWide": lo_base,
    }
    for ob_name, base in tex_map.items():
        ob = bpy.data.objects[ob_name]
        ob.data.materials.clear()
        ob.data.materials.append(tex_material(ob_name + "_Mat", base))
        for p in ob.data.polygons:
            p.material_index = 0

    export_meshes = [body_head, body_upper, lower_wide, hair_ob, glasses_ob]
    for o in export_meshes:
        o.hide_viewport = False
        o.hide_set(False)
        o.hide_render = False

    # 5. Render multi-angle preview sheet BEFORE export!
    render_preview(rig, export_meshes, tex_map)

    # 6. Export self-contained FBX pack for Studio Import 3D
    bpy.ops.object.select_all(action='DESELECT')
    for o in export_meshes + [rig]:
        o.select_set(True)
    bpy.context.view_layer.objects.active = rig
    fbx_path = os.path.join(UP, "villager_ajarn_dam.fbx")
    bpy.ops.export_scene.fbx(
        filepath=fbx_path,
        use_selection=True,
        object_types={'ARMATURE', 'MESH'},
        global_scale=STUDS_PER_M,
        apply_scale_options='FBX_SCALE_NONE',
        axis_forward='-Z',
        axis_up='Y',
        bake_space_transform=False,
        add_leaf_bones=False,
        primary_bone_axis='Y',
        secondary_bone_axis='X',
        use_armature_deform_only=True,
        mesh_smooth_type='FACE',
        path_mode='COPY',
        embed_textures=False,
        bake_anim=False,
        use_mesh_modifiers=False,
    )
    L("exported FBX:", fbx_path)

    # Copy all referenced PNGs right beside the FBX so Roblox Studio 3D Importer loads them automatically
    data = open(fbx_path, "rb").read()
    copied = []
    for n in sorted(set(m.decode("latin1") for m in re.findall(rb"[\w\-]+\.png", data))):
        src = os.path.join(TEX, n)
        if os.path.exists(src):
            shutil.copyfile(src, os.path.join(UP, n))
            copied.append(n)
    shutil.rmtree(fbx_path[:-4] + ".fbm", ignore_errors=True)
    L("copied textures next to FBX:", copied)

    for o in export_meshes:
        L(f"  {o.name:18s} tris={sum(len(p.vertices) - 2 for p in o.data.polygons):5d}  mat={o.data.materials[0].name if o.data.materials else '-'}")

    # 7. Verify re-import
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=fbx_path)
    arm = [o for o in bpy.data.objects if o.type == 'ARMATURE']
    ms = [o for o in bpy.data.objects if o.type == 'MESH']
    zs = [(o.matrix_world @ v.co).z for o in ms if o.name in ("BodyHead", "BodyUpper", "LowerWide") for v in o.data.vertices]
    maxinf = max(len([g for g in v.groups if g.weight > 1e-4]) for o in ms for v in o.data.vertices)
    imgs = sorted({i.name for i in bpy.data.images})
    shutil.rmtree(fbx_path[:-4] + ".fbm", ignore_errors=True)
    L(f"re-import check: {len(ms)} meshes, {len(arm)} armature ({len(arm[0].data.bones) if arm else 0} bones), "
      f"height={max(zs) - min(zs):.2f} scene units, max_bones_per_vert={maxinf}, imgs={len(imgs)}")
    L("DONE")
except Exception:
    L(traceback.format_exc())
open(os.path.join(OUT, "ajarn_dam_report.txt"), "w", encoding="utf-8").write("\n".join(log))
