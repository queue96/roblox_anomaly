"""ผีโพง (PhiPhong): ใส่โครงกระดูก 20 ชิ้น (18 deform + root + nose_glow) สำหรับท่าคลาน 4 ขา / ดมพื้น / ขู่ / พุ่งชาร์จ
  in : assets/models/PhiPhong/PhiPhong_clean.blend  (12,000 tris, สูง 5.2 studs, เท้า z=0, หน้าหัน -Y)
       assets/models/PhiPhong/upload/PhiPhong_Color.png (1024x1024, ล้างสีแดง/เลือดแล้วตามกฎข้อ 0)
  out: assets/models/PhiPhong/upload/PhiPhong_Rigged.fbx  (พร้อม Import 3D เข้า Roblox Studio)
       assets/models/PhiPhong/PhiPhong_rigged.blend
       assets/models/PhiPhong/previews/rig_*.png          (ภาพตรวจท่าคลาน ดมพื้น ขู่ เพื่อเช็กว่าผิวไม่ฉีก)

  ชื่อกระดูก (ตรงมาตรฐานเดียวกับ KongkoiAnim / GhostAnimRunner / JumpscareController):
    root -> hips -> spine -> chest -> neck -> head (-> nose_glow)
    chest -> shoulder.L/R -> upper_arm.L/R -> forearm.L/R -> hand.L/R
    hips  -> thigh.L/R -> shin.L/R -> foot.L/R

  รัน:
    C:\\tools\\blender\\blender.exe -b --factory-startup --python tools/blender/phiphong_rig.py
"""

import math
import os

import bpy
import numpy as np
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "models", "PhiPhong")
UP = os.path.join(OUT, "upload")
PREV = os.path.join(OUT, "previews")
os.makedirs(UP, exist_ok=True)
os.makedirs(PREV, exist_ok=True)

bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, "PhiPhong_clean.blend"))
obj = bpy.data.objects["PhiPhong"]
for o in list(bpy.data.objects):
    if o != obj:
        bpy.data.objects.remove(o)

bpy.context.view_layer.objects.active = obj
obj.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# ผูก texture สะอาดจาก upload/PhiPhong_Color.png (ให้ FBX strip path ตรงชื่อไฟล์)
tex_path = os.path.join(UP, "PhiPhong_Color.png")
img = bpy.data.images.load(tex_path)
mat = bpy.data.materials.new("PhiPhong_Color")
mat.use_nodes = True
bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Roughness"].default_value = 0.85
tex_node = mat.node_tree.nodes.new("ShaderNodeTexImage")
tex_node.image = img
mat.node_tree.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
obj.data.materials.clear()
obj.data.materials.append(mat)

# ---------------------------------------------------------------- โครงกระดูก (วัดจากหน้าตัดจริงใน phiphong_prep.py)
# Blender coords: +X = ซ้ายของตัวผี (L), -X = ขวาของตัวผี (R), -Y = ด้านหน้า, +Z = ขึ้น
B = {
    "root": ((0.0, 0.0, 0.0), (0.0, -0.35, 0.0), None, False),
    "hips": ((0.0, -0.02, 2.22), (0.0, -0.02, 2.74), "root", True),
    "spine": ((0.0, -0.02, 2.74), (0.0, 0.02, 3.32), "hips", True),
    "chest": ((0.0, 0.02, 3.32), (0.0, 0.04, 3.96), "spine", True),
    "neck": ((0.0, 0.04, 3.96), (0.0, 0.02, 4.32), "chest", True),
    "head": ((0.0, 0.02, 4.32), (0.0, -0.08, 5.14), "neck", True),
    # จุดวางแสงเขียวจมูก (non-deform helper bone ติดกับ head, วัด NOSE_TIP จริงที่ y=-0.506 z=4.700)
    "nose_glow": ((0.0, -0.49, 4.68), (0.0, -0.62, 4.68), "head", False),
}

for s, sx in (("L", 1.0), ("R", -1.0)):
    # แขน (แยกไหปลาร้า ต้นแขน ปลายแขน มือ — ยก/ยันพื้นท่าคลานได้โดยไหล่ไม่บุบ)
    B["shoulder." + s] = ((0.16 * sx, 0.04, 3.88), (0.62 * sx, 0.01, 3.82), "chest", True)
    B["upper_arm." + s] = ((0.62 * sx, 0.01, 3.82), (1.02 * sx, 0.01, 3.16), "shoulder." + s, True)
    B["forearm." + s] = ((1.02 * sx, 0.01, 3.16), (1.34 * sx, -0.18, 2.42), "upper_arm." + s, True)
    B["hand." + s] = ((1.34 * sx, -0.18, 2.42), (1.44 * sx, -0.18, 1.90), "forearm." + s, True)

    # ขา (แยก L/R ชัดเจนตามช่องว่างหว่างขาจริง z=0..1.70 — พับเข่าคลานได้โดยขาไม่ดึงกัน)
    B["thigh." + s] = ((0.32 * sx, -0.03, 2.16), (0.39 * sx, -0.06, 1.24), "hips", True)
    B["shin." + s] = ((0.39 * sx, -0.06, 1.24), (0.42 * sx, 0.06, 0.25), "thigh." + s, True)
    B["foot." + s] = ((0.42 * sx, 0.06, 0.25), (0.44 * sx, -0.34, 0.06), "shin." + s, True)

arm_data = bpy.data.armatures.new("PhiPhongRig")
rig = bpy.data.objects.new("PhiPhongRig", arm_data)
bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
for o in bpy.context.view_layer.objects:
    o.select_set(o is rig)

bpy.ops.object.mode_set(mode="EDIT")
eb = arm_data.edit_bones
order = list(B.keys())
for name in order:
    h, t, _, deform = B[name]
    e = eb.new(name)
    e.head = Vector(h)
    e.tail = Vector(t)
    e.use_deform = deform
    # จัดแกน roll ให้สม่ำเสมอ (แกน X ของกระดูกชี้ไป +X โลก เพื่อให้หมุนรอบ X = ก้ม/เงย และเหวี่ยงแขนขาหน้า-หลังตรงกันทุกชิ้น)
    d = (e.tail - e.head).normalized()
    if abs(d.x) > 0.7:
        e.align_roll(Vector((0, 0, 1)))
    elif abs(d.z) > 0.7:
        e.align_roll(Vector((0, 1, 0)))
    else:
        e.align_roll(Vector((0, 0, 1)))

for name in order:
    p = B[name][2]
    if p:
        eb[name].parent = eb[p]
        eb[name].use_connect = False

bpy.ops.object.mode_set(mode="OBJECT")

# ---------------------------------------------------------------- น้ำหนักผิวแบบแยกโซน (กันขาพันกัน/แขนดึงชายเสื้อตอนคลาน)
V = np.array([tuple(v.co) for v in obj.data.vertices], dtype=np.float32)
X, Y, Z = V[:, 0], V[:, 1], V[:, 2]


def seg_dist(P, a, b):
    a = np.array(a, dtype=np.float32)
    b = np.array(b, dtype=np.float32)
    ab = b - a
    denom = max(float(ab @ ab), 1e-9)
    t = np.clip(((P - a) @ ab) / denom, 0.0, 1.0)
    return np.linalg.norm(P - (a + t[:, None] * ab), axis=1)


deform_names = [n for n in order if B[n][3]]
D = {n: seg_dist(V, B[n][0], B[n][1]) for n in deform_names}

# สร้าง mask อนุญาตต่อกระดูกแต่ละชิ้นอย่างชัดเจน
allowed = {}
for n in deform_names:
    ok = np.ones(len(V), dtype=bool)
    if n.startswith(("thigh.", "shin.", "foot.")):
        sx = 1.0 if n.endswith(".L") else -1.0
        # ขาซ้ายไม่ดึงขาขวาเด็ดขาด (มีช่องว่างระหว่างขาจนถึง z=1.70)
        if n.startswith("thigh."):
            ok = ((X * sx) > -0.02) & (Z < 2.48) & (Z > 0.85) & (np.abs(X) < 0.78)
        elif n.startswith("shin."):
            ok = ((X * sx) > 0.0) & (Z < 1.55) & (np.abs(X) < 0.75)
        else:  # foot
            ok = ((X * sx) > 0.0) & (Z < 0.55) & (np.abs(X) < 0.75)
    elif n.startswith(("upper_arm.", "forearm.", "hand.")):
        sx = 1.0 if n.endswith(".L") else -1.0
        if n.startswith("upper_arm."):
            # แขนบน+แขนเสื้อ: กันไม่ให้ดึงชายเสื้อใต้รักแร้ (ลำตัวกว้าง |X|<=0.55)
            ok = ((((X * sx) > 0.58) & (Z > 3.18)) | (((X * sx) > 0.74) & (Z > 2.75))) & (Z < 4.25)
        elif n.startswith("forearm."):
            ok = ((X * sx) > 0.82) & (Z > 2.05) & (Z < 3.45)
        else:  # hand
            ok = ((X * sx) > 1.08) & (Z > 1.70) & (Z < 2.65)
    elif n.startswith("shoulder."):
        sx = 1.0 if n.endswith(".L") else -1.0
        ok = ((X * sx) > 0.05) & ((X * sx) < 0.95) & (Z > 3.25) & (Z < 4.28)
    elif n == "hips":
        # สะโพก+เอวกางเกง ไม่ดึงเข่าและไม่ดึงแขน
        ok = (Z > 1.72) & (Z < 3.05) & (np.abs(X) < 0.72)
    elif n == "spine":
        ok = (Z > 2.35) & (Z < 3.65) & (np.abs(X) < 0.72)
    elif n == "chest":
        ok = (Z > 2.95) & (Z < 4.22) & (np.abs(X) < 0.82)
    elif n == "neck":
        ok = (Z > 3.72) & (Z < 4.60) & (np.abs(X) < 0.45)
    elif n == "head":
        # หัวและปลายผม (ผมยาวด้านหลังห้อยลงมาถึง ~z=4.05 ที่ y>0.12)
        ok = ((Z > 4.20) | ((Z > 3.96) & (Y > 0.14))) & (np.abs(X) < 0.48)
    allowed[n] = ok

W = np.zeros((len(V), len(deform_names)), dtype=np.float32)
for j, n in enumerate(deform_names):
    W[:, j] = np.where(allowed[n], 1.0 / (D[n] + 0.025) ** 4, 0.0)

# เก็บไม่เกิน 3 กระดูกต่อจุดแล้ว normalize
top_idx = np.argsort(-W, axis=1)
keep = np.zeros_like(W, dtype=bool)
rows = np.arange(len(V))[:, None]
keep[rows, top_idx[:, :3]] = True
W = np.where(keep, W, 0.0)
row_sum = W.sum(axis=1, keepdims=True)
orphan = row_sum[:, 0] == 0
if orphan.any():
    # จุดตกหล่น: จับคู่กระดูก deform ที่ใกล้ที่สุด
    allD = np.stack([D[n] for n in deform_names], axis=1)
    W[orphan, np.argmin(allD[orphan], axis=1)] = 1.0
    row_sum = W.sum(axis=1, keepdims=True)
W = W / row_sum

for g in list(obj.vertex_groups):
    obj.vertex_groups.remove(g)
for j, n in enumerate(deform_names):
    g = obj.vertex_groups.new(name=n)
    nz_i = np.nonzero(W[:, j] > 0.005)[0]
    for i in nz_i:
        g.add([int(i)], float(W[i, j]), "REPLACE")

# เกลี่ยรอยต่อข้อต่อให้นุ่ม แล้วล็อกไม่เกิน 4 กระดูก (มาตรฐาน Roblox)
bpy.context.view_layer.objects.active = obj
for o in bpy.context.view_layer.objects:
    o.select_set(o is obj)
bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
bpy.ops.object.vertex_group_smooth(group_select_mode="ALL", factor=0.45, repeat=2)
bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
bpy.ops.object.mode_set(mode="OBJECT")

obj.parent = rig
mod = obj.modifiers.new("Armature", "ARMATURE")
mod.object = rig

# เซฟ .blend ที่ใส่กระดูกแล้ว (พักท่าปกติ)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "PhiPhong_rigged.blend"))

# ---------------------------------------------------------------- เรนเดอร์ทดสอบท่าคลาน 4 ขา / ดมพื้น / ขู่
scn = bpy.context.scene
for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
    try:
        scn.render.engine = eng
        break
    except TypeError:
        continue
scn.render.resolution_x = scn.render.resolution_y = 768
w = bpy.data.worlds.new("W")
w.use_nodes = True
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.38, 0.40, 0.44, 1)
bg.inputs[1].default_value = 1.25
scn.world = w
for rot, energy in (((math.radians(50), 0, math.radians(30)), 3.5), ((math.radians(60), 0, math.radians(200)), 1.5)):
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = energy
    sun.rotation_euler = rot
    scn.collection.objects.link(sun)

cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scn.collection.objects.link(cam)
scn.camera = cam


def shot(name, loc, look):
    cam.location = loc
    cam.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scn.render.filepath = os.path.join(PREV, name)
    bpy.ops.render.render(write_still=True)


def set_pose(rots, hips_loc=(0.0, 0.0, 0.0)):
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.location = (0.0, 0.0, 0.0)
    # hips bone local Y points +Z world, X points +X world, Z points -Y world (aligned to -Y ref)
    # แปลง world offset -> bone space
    if hips_loc != (0.0, 0.0, 0.0):
        hp = rig.pose.bones["hips"]
        inv = hp.bone.matrix_local.to_3x3().inverted()
        hp.location = inv @ Vector(hips_loc)
    for n, (rx, ry, rz) in rots.items():
        if n in rig.pose.bones:
            rig.pose.bones[n].rotation_euler = (math.radians(rx), math.radians(ry), math.radians(rz))
    bpy.context.view_layer.update()


# 1) Rest pose
set_pose({})
shot("rig_rest_front.png", (0, -11.5, 2.7), (0, 0, 2.6))
shot("rig_rest_side.png", (11.5, 0, 2.7), (0, 0, 2.6))

# 2) All-fours crawl pose (คว่ำหน้าคลาน 4 ขาติดพื้น: มือซ้ายก้าวยื่นหน้า เข่าพับ หลังค่อม เงยหัวมองทาง)
# หมายเหตุ: ด้วย align_roll(+Y), local +X ของ hips ชี้ไป -X โลก -> หมุน -X = โน้มไปข้างหน้า (-Y, คว่ำตัวลงคลาน!)
crawl_pose = {
    "hips": (-78, 0, 4),
    "spine": (-8, 0, -4),
    "chest": (-6, 0, 4),
    "neck": (36, 0, 0),
    "head": (34, 0, -6),
    "shoulder.L": (0, 0, 12),
    "shoulder.R": (0, 0, -12),
    "upper_arm.L": (-102, 10, 26),
    "upper_arm.R": (-78, -10, -26),
    "forearm.L": (-18, 0, 0),
    "forearm.R": (-28, 0, 0),
    "hand.L": (65, 0, 0),
    "hand.R": (55, 0, 0),
    "thigh.L": (20, 0, 8),
    "thigh.R": (46, 0, -8),
    "shin.L": (-100, 0, 0),
    "shin.R": (-118, 0, 0),
    "foot.L": (45, 0, 0),
    "foot.R": (55, 0, 0),
}
set_pose(crawl_pose, hips_loc=(0.0, 0.55, -1.05))
shot("rig_crawl_side.png", (10.5, -0.5, 2.0), (0, -0.5, 1.3))
shot("rig_crawl_34.png", (7.5, -7.5, 2.8), (0, -0.5, 1.3))

# 3) Sniffing low to paddy water (ก้มหัวลงต่ำจ่อน้ำ)
sniff_pose = dict(crawl_pose)
sniff_pose["neck"] = (-12, 0, 0)
sniff_pose["head"] = (-10, 0, 8)
sniff_pose["upper_arm.L"] = (-86, 10, 24)
sniff_pose["upper_arm.R"] = (-86, -10, -24)
sniff_pose["forearm.L"] = (-52, 0, 0)
sniff_pose["forearm.R"] = (-52, 0, 0)
set_pose(sniff_pose, hips_loc=(0.0, 0.55, -1.25))
shot("rig_sniff_side.png", (10.5, -0.5, 1.8), (0, -0.5, 1.1))

# 4) Alert hiss pose (โดนไฟฉายส่อง -> ชะงักเงยตัวเงยหน้าขึ้นจ้อง)
alert_pose = dict(crawl_pose)
alert_pose["hips"] = (-52, 0, 0)
alert_pose["spine"] = (14, 0, 0)
alert_pose["chest"] = (14, 0, 0)
alert_pose["neck"] = (28, 0, 8)
alert_pose["head"] = (26, 0, 14)
alert_pose["upper_arm.L"] = (-68, 8, 22)
alert_pose["upper_arm.R"] = (-68, -8, -22)
set_pose(alert_pose, hips_loc=(0.0, 0.45, -0.85))
shot("rig_alert_front.png", (2.5, -9.5, 2.4), (0, -0.5, 1.6))

# รีเซ็ตกลับท่าพักก่อน Export FBX
set_pose({})

# ---------------------------------------------------------------- Export FBX สำหรับ Import 3D ใน Roblox Studio
for o in bpy.context.scene.objects:
    o.select_set(o in (obj, rig))
bpy.context.view_layer.objects.active = rig

fbx_out = os.path.join(UP, "PhiPhong_Rigged.fbx")
bpy.ops.export_scene.fbx(
    filepath=fbx_out,
    use_selection=True,
    apply_scale_options="FBX_SCALE_NONE",
    axis_forward="-Z",
    axis_up="Y",
    bake_space_transform=False,
    object_types={"MESH", "ARMATURE"},
    mesh_smooth_type="FACE",
    add_leaf_bones=False,
    primary_bone_axis="Y",
    secondary_bone_axis="X",
    armature_nodetype="NULL",
    bake_anim=False,
    path_mode="STRIP",
    embed_textures=False,
)

tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
unweighted = sum(1 for v in obj.data.vertices if len(v.groups) == 0)
print(f"RIG_DONE|fbx={fbx_out}|tris={tris}|verts={len(V)}|bones={len(order)}|deform={len(deform_names)}|unweighted={unweighted}|orphans={int(orphan.sum())}")
for n in order:
    h, t, p, df = B[n]
    print(f"BONE|{n}|parent={p}|deform={df}|head={h}|tail={t}")
