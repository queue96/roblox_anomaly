# เสือสมิง (ผีใหญ่ Saming, 2026-12-07): ใส่โครงกระดูกเสือสี่ขาให้ตัว Hy3D ที่ทำด้วย hy3d_to_roblox.py
#
#   blender.exe --background --factory-startup --python saming_rig.py
#
# in : assets/models/Saming/Saming.blend   (low mesh "Saming" 9000 tris, สูง 1.0 m หัวไปทาง -Y หางไป +Y เท้าที่ z 0)
# out: assets/models/Saming/upload/Saming.fbx           (mesh + rig "SamingRig", แทนไฟล์ mesh เปล่า; texture เดิม)
#      assets/models/Saming/Saming_rigged.blend
#      assets/models/Saming/previews/Saming_pose_<ท่า>.png  (ท่าที่เกมใช้: เดิน ยืนสองขา ก้มหัว คำราม)
#
# กระดูก (ชื่อที่ client/SamingFX ใช้ขยับในเกม):
#   Root -> Hips -> Spine1 -> Spine2 -> Chest -> Neck -> Head
#   Hips -> Tail1..Tail4
#   Chest -> FrontUpper.L/R -> FrontLower.L/R -> FrontPaw.L/R
#   Hips  -> BackUpper.L/R  -> BackLower.L/R  -> BackPaw.L/R
# ข้อต่อวัดจากตัวจริง (เท้า 4 จุดบนพื้น, แกนขาไล่จากเท้าขึ้นไป, ท้อง/หลังตามแนวตัว, หางตามแนวเนื้อหาง)
# น้ำหนัก: คำนวณเอง (ระยะถึงกระดูก ^4) จำกัดว่าขาไหนมีผลกับเนื้อตรงไหน (ขาซ้ายไม่ดึงขาขวา, ขาไม่ดึงหลัง)
#   ไม่ใช้ bone heat ของ Blender: ตัว AI ต่อขาเข้ากับอกแนบกัน heat มักรั่วข้ามขาหรือหาคำตอบไม่ได้

import bpy, sys, os, math
import numpy as np
from mathutils import Vector

M = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "Saming"))
UP = os.path.join(M, "upload")
PREV = os.path.join(M, "previews")


def log(*a):
    print("[saming]", *a, flush=True)


bpy.ops.wm.open_mainfile(filepath=os.path.join(M, "Saming.blend"))
body = bpy.data.objects["Saming"]
me = body.data
co = np.empty(len(me.vertices) * 3, np.float32)
me.vertices.foreach_get("co", co)
co = co.reshape(-1, 3)
co = co @ np.array(body.matrix_world)[:3, :3].T + np.array(body.matrix_world)[:3, 3]
X, Y, Z = co[:, 0], co[:, 1], co[:, 2]
ymin, ymax = float(Y.min()), float(Y.max())
log(f"verts {len(co)} y {ymin:.3f}..{ymax:.3f} z {Z.min():.3f}..{Z.max():.3f}")

# ---------------------------------------------------------------- จุดสำคัญจากตัวจริง
feet = co[Z < 0.045]
fy_mid = float(np.median(feet[:, 1]))
paws = {}
for side, sx in (("L", 1), ("R", -1)):
    for end, front in (("Front", True), ("Back", False)):
        sel = feet[((feet[:, 0] * sx) > 0) & ((feet[:, 1] < fy_mid) == front)]
        paws[end + side] = sel.mean(0) if len(sel) else np.array([0.12 * sx, -0.4 if front else 0.4, 0.02])
for k, v in paws.items():
    log("paw", k, np.round(v, 3))
front_y = (paws["FrontL"][1] + paws["FrontR"][1]) / 2
back_y = (paws["BackL"][1] + paws["BackR"][1]) / 2


def slice_z(y, r=0.04, xr=0.08):
    """ท้อง (z ต่ำสุดของเนื้อตัวที่สูงกว่าขา) และหลัง (z สูงสุด) ตรงแนว y นี้"""
    s = co[(np.abs(Y - y) < r) & (np.abs(X) < xr)]
    s = s[s[:, 2] > 0.2]
    if len(s) == 0:
        return 0.35, 0.85
    return float(s[:, 2].min()), float(s[:, 2].max())


belly_mid, top_mid = slice_z((front_y + back_y) / 2)
log(f"front_y {front_y:.3f} back_y {back_y:.3f} belly {belly_mid:.3f} top {top_mid:.3f}")


def body_mid(y):
    b, t = slice_z(y)
    return Vector((0, y, (b + t) / 2))


hips = body_mid(back_y)
chest = body_mid(front_y)
belly_front, top_front = slice_z(front_y)
belly_back, top_back = slice_z(back_y)

# หัว: ส่วนหน้าสุดของตัว (หน้าขาหน้า) ที่สูงกว่าอก
head_pts = co[(Y < ymin + 0.22) & (Z > 0.35)]
head_c = Vector(head_pts.mean(0).tolist())
nose = co[np.argmin(Y)]
neck_base = Vector((0, front_y - 0.10, max(chest.z, top_front - 0.12)))
head_base = Vector((0, (head_c.y + neck_base.y) / 2 + 0.02, head_c.z + 0.02))
head_tip = Vector((0, float(nose[1]) + 0.04, head_c.z - 0.02))
log("head", tuple(round(v, 3) for v in head_c), "nose", np.round(nose, 3))

# หาง: เนื้อหลังสะโพกออกไป ไล่ตามแนว y
tail_start_y = back_y + 0.20
tail = co[(Y > tail_start_y) & (Z > 0.15)]
if len(tail) < 20:
    tail_start_y = back_y + 0.12
    tail = co[(Y > tail_start_y) & (Z > 0.15)]
edges = np.linspace(tail[:, 1].min(), tail[:, 1].max(), 6)
tail_pts = []
for i in range(5):
    s = tail[(tail[:, 1] >= edges[i]) & (tail[:, 1] <= edges[i + 1])]
    if len(s):
        tail_pts.append(Vector(s.mean(0).tolist()))
tail_pts[0] = Vector((0, tail_pts[0].y, tail_pts[0].z))
tail_pts.insert(0, Vector((0, back_y + 0.06, top_back - 0.08)))
log("tail", [tuple(round(c, 2) for c in p) for p in tail_pts])


def column(paw, levels, r=0.11):
    """แกนกลางขาที่ความสูงต่างๆ: ไล่จากเท้าขึ้นไป ใช้จุดก่อนหน้าเป็นศูนย์กลางหา (ขาเฉียงได้)"""
    cx, cy = paw[0], paw[1]
    pts = []
    for z in levels:
        s = co[(np.abs(Z - z) < 0.025) & ((X - cx) ** 2 + (Y - cy) ** 2 < r * r)]
        if len(s):
            cx, cy = float(s[:, 0].mean()), float(s[:, 1].mean())
        pts.append(Vector((cx, cy, z)))
    return pts


bones = {}  # name -> (head, tail, parent)
bones["Root"] = (Vector((0, (front_y + back_y) / 2, 0)), Vector((0, (front_y + back_y) / 2 - 0.15, 0)), None)
sp = [hips.lerp(chest, t) for t in (0, 0.34, 0.67, 1.0)]
bones["Hips"] = (Vector((0, back_y + 0.08, hips.z)), sp[0], "Root")
bones["Spine1"] = (sp[0], sp[1], "Hips")
bones["Spine2"] = (sp[1], sp[2], "Spine1")
bones["Chest"] = (sp[2], sp[3], "Spine2")
bones["Neck"] = (sp[3], head_base, "Chest")
bones["Head"] = (head_base, head_tip, "Neck")
for i in range(4):
    bones[f"Tail{i + 1}"] = (tail_pts[i], tail_pts[i + 1], "Hips" if i == 0 else f"Tail{i}")

for side, sx in (("L", 1), ("R", -1)):
    pf = paws["Front" + side]
    belly_f = belly_front
    c = column(pf, [0.05, 0.12, 0.20, 0.28, belly_f - 0.04])
    shoulder = Vector((c[-1].x * 0.75, c[-1].y + 0.03, (belly_f + top_front) / 2 + 0.05))
    elbow = c[-1]
    wrist = c[1]
    toe = Vector((pf[0], pf[1] - 0.09, 0.03))
    bones["FrontUpper." + side] = (shoulder, elbow, "Chest")
    bones["FrontLower." + side] = (elbow, wrist, "FrontUpper." + side)
    bones["FrontPaw." + side] = (wrist, toe, "FrontLower." + side)

    pb = paws["Back" + side]
    belly_b = belly_back
    c = column(pb, [0.05, 0.12, 0.18, 0.26, 0.34, belly_b - 0.02])
    hip = Vector((c[-1].x * 0.75, back_y + 0.02, (belly_b + top_back) / 2))
    knee = c[-1]
    hock = c[2]
    toe = Vector((pb[0], pb[1] - 0.09, 0.03))
    bones["BackUpper." + side] = (hip, knee, "Hips")
    bones["BackLower." + side] = (knee, hock, "BackUpper." + side)
    bones["BackPaw." + side] = (hock, toe, "BackLower." + side)

# ---------------------------------------------------------------- สร้าง armature
for o in list(bpy.data.objects):
    if o.type == "ARMATURE":
        bpy.data.objects.remove(o)
arm = bpy.data.armatures.new("SamingRig")
rig = bpy.data.objects.new("SamingRig", arm)
bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
for o in bpy.context.view_layer.objects:
    o.select_set(o is rig)
bpy.ops.object.mode_set(mode="EDIT")
eb = arm.edit_bones
for name, (h, t, parent) in bones.items():
    b = eb.new(name)
    b.head, b.tail = h, t
    d = (t - h).normalized()
    # แกน X ของทุกกระดูก = แนวซ้าย-ขวาของโลก: หมุนรอบ X = ก้ม/เงย/เหวี่ยงขาหน้า-หลัง (โค้ดในเกมหมุนแกนนี้)
    ref = Vector((0, 0, 1)) if abs(d.z) < 0.7 else Vector((0, -1, 0))
    b.align_roll(ref)
    b.use_deform = name != "Root"
for name, (h, t, parent) in bones.items():
    if parent:
        eb[name].parent = eb[parent]
        eb[name].use_connect = False
bpy.ops.object.mode_set(mode="OBJECT")
log("bones", len(arm.bones))

# ---------------------------------------------------------------- น้ำหนัก
def seg_dist(p, a, b):
    ab = b - a
    t = np.clip(((p - a) @ ab) / max(float(ab @ ab), 1e-9), 0, 1)
    return np.linalg.norm(p - (a + t[:, None] * ab), axis=1)


segs = {n: (np.array(h[:]), np.array(t[:])) for n, (h, t, p) in bones.items() if n != "Root"}
D = {n: seg_dist(co, a, b) for n, (a, b) in segs.items()}
names = list(segs.keys())
big = 1e3


def belly_at(y):
    return np.interp(y, [front_y, back_y], [belly_front, belly_back])


low = Z < belly_at(Y) + 0.05
allowed = {}
for n in names:
    ok = np.ones(len(co), bool)
    if n.startswith(("Front", "Back")):
        sx = 1 if n.endswith(".L") else -1
        ok = ((X * sx) > -0.02) & (Z < belly_at(Y) + (0.16 if "Upper" in n else 0.02))
        if "Upper" not in n:
            ok &= low
    elif n.startswith("Tail"):
        ok = Y > tail_start_y - 0.06
    elif n in ("Head",):
        ok = Y < front_y - 0.05
    elif n == "Neck":
        ok = Y < front_y + 0.12
    else:
        # ตัว: ไม่ดึงปลายขาท่อนล่าง และไม่ดึงหาง
        ok = ~(low & (Z < 0.22)) & (Y < tail_start_y + 0.02)
    allowed[n] = ok

W = np.zeros((len(co), len(names)), np.float32)
for j, n in enumerate(names):
    d = np.where(allowed[n], D[n], big)
    W[:, j] = np.where(allowed[n], 1.0 / (d + 0.012) ** 4, 0)
# เก็บ 3 กระดูกที่แรงสุด
order = np.argsort(-W, axis=1)
keep = np.zeros_like(W, bool)
rows = np.arange(len(co))[:, None]
keep[rows, order[:, :3]] = True
W = np.where(keep, W, 0)
s = W.sum(1, keepdims=True)
orphan = (s[:, 0] == 0)
if orphan.any():
    # จุดที่ไม่ผ่านเงื่อนไขไหนเลย: ใช้กระดูกที่ใกล้สุดแบบไม่จำกัด
    allD = np.stack([D[n] for n in names], 1)
    W[orphan, np.argmin(allD[orphan], 1)] = 1
    s = W.sum(1, keepdims=True)
W = W / s
for o in list(body.vertex_groups):
    body.vertex_groups.remove(o)
for j, n in enumerate(names):
    g = body.vertex_groups.new(name=n)
    idx = np.nonzero(W[:, j] > 0.001)[0]
    for i in idx:
        g.add([int(i)], float(W[i, j]), "REPLACE")
log("weighted; orphan verts", int(orphan.sum()))

# เกลี่ยน้ำหนักให้รอยต่อนุ่ม แล้ว normalize
bpy.context.view_layer.objects.active = body
for o in bpy.context.view_layer.objects:
    o.select_set(o is body)
bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
bpy.ops.object.vertex_group_smooth(group_select_mode="ALL", factor=0.5, repeat=2)
bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
bpy.ops.object.vertex_group_normalize_all(lock_active=False)
bpy.ops.object.mode_set(mode="OBJECT")

for m in list(body.modifiers):
    body.modifiers.remove(m)
body.parent = rig
body.matrix_parent_inverse = rig.matrix_world.inverted()
mod = body.modifiers.new("Armature", "ARMATURE")
mod.object = rig

# ---------------------------------------------------------------- export (เหมือน hy3d_rig_swap: 1 m = 3.5 studs)
for o in bpy.context.view_layer.objects:
    o.select_set(o in (rig, body))
bpy.context.view_layer.objects.active = rig
fbx_path = os.path.join(UP, "Saming.fbx")
bpy.ops.export_scene.fbx(filepath=fbx_path, use_selection=True, apply_scale_options="FBX_SCALE_NONE", axis_forward="-Z",
                         axis_up="Y", bake_space_transform=False, object_types={"ARMATURE", "MESH"}, mesh_smooth_type="FACE",
                         path_mode="STRIP", embed_textures=False, use_mesh_modifiers=False, add_leaf_bones=False,
                         primary_bone_axis="Y", secondary_bone_axis="X", bake_anim=False, global_scale=3.5,
                         use_armature_deform_only=False)
log("exported", fbx_path)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(M, "Saming_rigged.blend"), compress=True)

# ---------------------------------------------------------------- ท่าทดสอบ (ท่าเดียวกับที่เกมจะใช้)
scn = bpy.context.scene
for o in list(scn.objects):
    if o.type in ("CAMERA", "LIGHT"):
        bpy.data.objects.remove(o)
try:
    scn.render.engine = "BLENDER_EEVEE_NEXT"
except TypeError:
    scn.render.engine = "BLENDER_EEVEE"
scn.render.resolution_x, scn.render.resolution_y = 1000, 700
w = bpy.data.worlds.new("w"); scn.world = w
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.62, 0.66, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 1.4
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
scn.collection.objects.link(sun)
sun.data.energy = 3
sun.rotation_euler = (math.radians(50), 0, math.radians(30))
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scn.collection.objects.link(cam)
scn.camera = cam
cam.data.lens = 40


def pose(spec):
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0, 0, 0)
        pb.location = (0, 0, 0)
    for n, (rx, ry, rz) in spec.items():
        if n == "_loc":
            continue
        rig.pose.bones[n].rotation_euler = (math.radians(rx), math.radians(ry), math.radians(rz))
    loc = spec.get("_loc")
    rig.pose.bones["Root"].location = loc or (0, 0, 0)


POSES = {
    "rest": {},
    "walk": {"FrontUpper.L": (25, 0, 0), "FrontLower.L": (-15, 0, 0), "FrontUpper.R": (-20, 0, 0), "FrontLower.R": (25, 0, 0),
             "BackUpper.L": (-20, 0, 0), "BackLower.L": (20, 0, 0), "BackUpper.R": (22, 0, 0), "BackLower.R": (-10, 0, 0),
             "Tail1": (10, 0, 12), "Tail2": (8, 0, 10)},
    "rear": {"Hips": (50, 0, 0), "BackUpper.L": (-45, 0, 0), "BackUpper.R": (-45, 0, 0), "FrontUpper.L": (-40, 0, 0),
             "FrontUpper.R": (-40, 0, 0), "FrontLower.L": (70, 0, 0), "FrontLower.R": (70, 0, 0), "Neck": (-25, 0, 0),
             "Head": (-10, 0, 0), "Tail1": (-35, 0, 0)},
    "crouch_head_down": {"Chest": (-8, 0, 0), "Neck": (25, 0, 0), "Head": (15, 0, 0), "FrontUpper.L": (20, 0, 0),
                         "FrontUpper.R": (20, 0, 0), "FrontLower.L": (-30, 0, 0), "FrontLower.R": (-30, 0, 0), "Tail1": (20, 0, 0)},
    "roar": {"Chest": (-10, 0, 0), "Neck": (-25, 0, 0), "Head": (-20, 0, 0), "Tail1": (-20, 0, 15), "Tail2": (-15, 0, 10)},
}
ctr = Vector((0, (ymin + ymax) / 2, 0.45))
for pname, spec in POSES.items():
    pose(spec)
    bpy.context.view_layer.update()
    for vname, d in (("side", (1, 0, 0.15)), ("q34", (0.7, -0.7, 0.35))):
        cam.location = ctr + Vector(d).normalized() * 3.4
        cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
        scn.render.filepath = os.path.join(PREV, f"Saming_pose_{pname}_{vname}.png")
        bpy.ops.render.render(write_still=True)
pose({})
log("done")
