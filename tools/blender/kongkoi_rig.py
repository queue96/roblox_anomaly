"""กองกอย: ใส่กระดูกให้โมเดล (จาก kongkoi_prep.py -> upload/Kongkoi.fbx) แล้ว export เป็น FBX มีกระดูกสำหรับ Import 3D

  รัน:  D:\\blender-5.2.4\\blender.exe -b --factory-startup --python tools/blender/kongkoi_rig.py -- <Kongkoi.fbx> <Kongkoi_Color.png> <out_dir>
  ออก:  <out_dir>/upload_rigged/Kongkoi_Rigged.fbx (+ texture เดิม: ใช้รูปที่อัปโหลดแล้ว 82039774387310 ได้เลย)
        <out_dir>/previews/rig_*.png (ท่าทดสอบ: เช็กว่าผิวตามกระดูกไม่ฉีก)

  ท่าทางไม่ได้อยู่ในไฟล์นี้: client/KongkoiAnim หมุนกระดูกเองทุกเฟรม (ไม่ต้องอัปโหลด Animation)
  ตำแหน่งข้อต่อวัดจากการตัดแนวนอนของ mesh (สูง 4.6, หน้าหัน -Y ของ Blender, ขาเดียวอยู่กลางตัว):
    เท้า z 0 · เข่า ~1.35 · สะโพก ~2.0 · ไหล่ ~3.35 (x ±0.75) · ศอก ~2.8 (x ±1.15) · ข้อมือ ~2.15 (x ±1.5) · คอ ~3.75 · หัวถึง 4.6
  ด้าน L = +X ของ Blender (ซ้ายของตัวผีเมื่อมันหันหน้า -Y)
  น้ำหนักผิว: คำนวณเองจากระยะถึงแกนกระดูก (heat weighting ของ Blender ล้มบ่อยกับ mesh Hy3D ที่มีเส้นผมแยกชิ้น)
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1 :]
FBX, TEX, OUT = argv[0], argv[1], argv[2]
UP = os.path.join(OUT, "upload_rigged")
PREV = os.path.join(OUT, "previews")
os.makedirs(UP, exist_ok=True)
os.makedirs(PREV, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=FBX)
obj = next(o for o in bpy.context.scene.objects if o.type == "MESH")
for o in list(bpy.context.scene.objects):
    if o != obj:
        bpy.data.objects.remove(o)
bpy.context.view_layer.objects.active = obj
obj.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
obj.name = "Kongkoi"

# texture (ให้ Import 3D เห็นรูป: ชื่อไฟล์เดียวกับที่อัปโหลดแล้ว)
img = bpy.data.images.load(TEX)
mat = bpy.data.materials.new("Kongkoi_Color")
mat.use_nodes = True
bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
tex.image = img
mat.node_tree.links.new(tex.outputs[0], bsdf.inputs[0])
obj.data.materials.clear()
obj.data.materials.append(mat)

# ---------------------------------------------------------------- กระดูก (head, tail, parent)
B = {
    "hips": ((0, 0.10, 2.02), (0, 0.15, 2.55), None),
    "spine": ((0, 0.15, 2.55), (0, 0.20, 3.00), "hips"),
    "chest": ((0, 0.20, 3.00), (0, 0.10, 3.55), "spine"),
    "neck": ((0, 0.06, 3.58), (0, -0.02, 3.88), "chest"),
    "head": ((0, -0.02, 3.88), (0, -0.10, 4.55), "neck"),
    "thigh": ((0, 0.02, 2.02), (0, -0.20, 1.36), "hips"),
    "shin": ((0, -0.20, 1.36), (0, -0.04, 0.26), "thigh"),
    "foot": ((0, -0.04, 0.26), (0.03, -0.40, 0.05), "shin"),
}
for s, sx in (("L", 1), ("R", -1)):
    B["shoulder." + s] = ((0.15 * sx, 0.15, 3.42), (0.74 * sx, 0.15, 3.38), "chest")
    B["upper_arm." + s] = ((0.74 * sx, 0.15, 3.36), (1.15 * sx, 0.10, 2.80), "shoulder." + s)
    B["forearm." + s] = ((1.15 * sx, 0.10, 2.80), (1.50 * sx, -0.15, 2.15), "upper_arm." + s)
    B["hand." + s] = ((1.50 * sx, -0.15, 2.15), (1.50 * sx, -0.22, 1.78), "forearm." + s)

arm_data = bpy.data.armatures.new("KongkoiRig")
rig = bpy.data.objects.new("KongkoiRig", arm_data)
bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
eb = arm_data.edit_bones
order = list(B.keys())
for name in order:
    h, t, _ = B[name]
    e = eb.new(name)
    e.head = Vector(h)
    e.tail = Vector(t)
    e.roll = 0
for name in order:
    p = B[name][2]
    if p:
        eb[name].parent = eb[p]
        eb[name].use_connect = False
bpy.ops.object.mode_set(mode="OBJECT")

# ---------------------------------------------------------------- น้ำหนักผิว
V = np.array([tuple(v.co) for v in obj.data.vertices])


def seg_dist(P, a, b):
    a, b = np.array(a, float), np.array(b, float)
    ab = b - a
    t = np.clip(((P - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(P - (a + t[:, None] * ab), axis=1)


D = {n: seg_dist(V, B[n][0], B[n][1]) for n in order}
x, z = V[:, 0], V[:, 2]
LEG = ["thigh", "shin", "foot"]
ARM = {s: ["upper_arm." + s, "forearm." + s, "hand." + s] for s in ("L", "R")}
TORSO = ["hips", "spine", "chest", "neck", "head", "shoulder.L", "shoulder.R"]
groups = np.empty(len(V), dtype=object)
for i in range(len(V)):
    if z[i] < 1.95 and abs(x[i]) < 0.45:
        g = LEG
    elif z[i] < 2.15 and abs(x[i]) < 0.45:
        g = LEG[:1] + ["hips"]  # ข้อสะโพก: ผสมต้นขากับสะโพก
    elif abs(x[i]) > 0.66 and z[i] < 3.32:
        g = ARM["L" if x[i] > 0 else "R"] + (["shoulder.L" if x[i] > 0 else "shoulder.R"] if z[i] > 3.0 else [])
    else:
        g = TORSO
    groups[i] = g

vg = {n: obj.vertex_groups.new(name=n) for n in order}
for i in range(len(V)):
    g = groups[i]
    d = np.array([D[n][i] for n in g]) + 0.02
    w = 1.0 / d**4
    top = np.argsort(-w)[:3]
    w = w[top] / w[top].sum()
    for k, j in enumerate(top):
        if w[k] > 0.02:
            vg[g[j]].add([i], float(w[k]), "REPLACE")

obj.parent = rig
mod = obj.modifiers.new("Armature", "ARMATURE")
mod.object = rig

# ---------------------------------------------------------------- ท่าทดสอบ (เรนเดอร์เช็กว่าผิวตามกระดูก)
scn = bpy.context.scene
for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
    try:
        scn.render.engine = eng
        break
    except TypeError:
        pass
scn.render.resolution_x = scn.render.resolution_y = 640
w = bpy.data.worlds.new("W")
w.use_nodes = True
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.42, 0.44, 0.48, 1)
bg.inputs[1].default_value = 1.2
scn.world = w
sun = bpy.data.objects.new("S", bpy.data.lights.new("S", "SUN"))
sun.data.energy = 3.5
sun.rotation_euler = (math.radians(50), 0, math.radians(30))
scn.collection.objects.link(sun)
cam = bpy.data.objects.new("C", bpy.data.cameras.new("C"))
scn.collection.objects.link(cam)
scn.camera = cam


def shot(name, loc, look=(0, 0, 2.3)):
    cam.location = loc
    cam.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scn.render.filepath = os.path.join(PREV, name)
    bpy.ops.render.render(write_still=True)


def pose(rots):
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0, 0, 0)
    for n, (rx, ry, rz) in rots.items():
        rig.pose.bones[n].rotation_euler = (math.radians(rx), math.radians(ry), math.radians(rz))
    bpy.context.view_layer.update()


pose({})
shot("rig_rest_front.png", (0, -11, 2.6))
shot("rig_rest_side.png", (11, 0, 2.6))
# ย่อตัว: เข่างอ สะโพกพับ ตัวก้ม แขนเหวี่ยงไปหลัง
pose({"thigh": (-35, 0, 0), "shin": (60, 0, 0), "foot": (-25, 0, 0), "spine": (20, 0, 0), "chest": (15, 0, 0),
      "neck": (-20, 0, 0), "upper_arm.L": (40, 0, 0), "upper_arm.R": (40, 0, 0), "forearm.L": (-30, 0, 0), "forearm.R": (-30, 0, 0)})
shot("rig_crouch_side.png", (11, 0, 2.3))
shot("rig_crouch_front.png", (0, -11, 2.3))
pose({"head": (0, 0, 35), "neck": (0, 0, 20), "upper_arm.L": (0, 0, 40), "forearm.R": (60, 0, 0)})
shot("rig_headtilt_front.png", (0, -11, 2.6))
pose({})

# ---------------------------------------------------------------- export
for o in bpy.context.scene.objects:
    o.select_set(o in (obj, rig))
bpy.context.view_layer.objects.active = rig
bpy.ops.export_scene.fbx(
    filepath=os.path.join(UP, "Kongkoi_Rigged.fbx"),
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
import shutil

shutil.copy(TEX, os.path.join(UP, "Kongkoi_Color.png"))
# จุดข้อต่อ (ไว้เทียบใน Studio)
for n in order:
    h, t, p = B[n]
    print(f"BONE|{n}|head={h}|tail={t}|parent={p}")
nz = sum(1 for v in obj.data.vertices if len(v.groups) == 0)
print(f"RIG_DONE|bones={len(order)}|verts={len(V)}|unweighted={nz}")
